"
I compare Pharo with the reference implementation on many inputs. The inputs and what the reference makes of them are in files that the scripts in the folder `checks` write. Read `docs/checks.md` to run everything.

	BrotliCheck new read: 'packed.records' comparedTo: 'originals.records'

A file of records has many byte strings: four bytes for the size of each, the lowest one first, and then its bytes.

Each check answers a report, as a string. It ends with how many records are wrong.
"
Class {
	#name : 'BrotliCheck',
	#superclass : 'Object',
	#instVars : [
		'count',
		'wrong',
		'report'
	],
	#category : 'Brotli-Checks',
	#package : 'Brotli-Checks'
}

{ #category : 'private' }
BrotliCheck >> addProblem: aString [

	wrong := wrong + 1.
	wrong > 20 ifTrue: [ ^ self ].
	report
		<< ('record {1}: {2}' format: {
						 count.
						 aString });
		lf
]

{ #category : 'initialization' }
BrotliCheck >> initialize [

	super initialize.
	count := 0.
	wrong := 0.
	report := WriteStream on: String new
]

{ #category : 'checks' }
BrotliCheck >> judge: damagedName comparedTo: verdictsName [
	"The verdict of the reference is empty if it refuses the data. Otherwise it is '1' and the bytes that it read."

	^ self records: damagedName with: verdictsName do: [ :damaged :verdict |
			  | result |
			  result := [ '1' asByteArray , (Brotli decompress: damaged maximumSize: 1 << 26) ]
				            on: BrotliError
				            do: [ #[  ] ].
			  result = verdict ]
]

{ #category : 'private' }
BrotliCheck >> nextRecordOf: aStream [

	^ aStream next: ((aStream next: 4) unsignedLongAt: 1 bigEndian: false)
]

{ #category : 'private' }
BrotliCheck >> note: aBlock [

	| isRight |
	isRight := aBlock
		           on: Error
		           do: [ :error |
				           self addProblem: error description.
				           true ].
	isRight ifFalse: [ self addProblem: 'the bytes are different' ].
	count := count + 1
]

{ #category : 'checks' }
BrotliCheck >> read: packedName comparedTo: originalsName [
	"Each packed record must give its original."

	^ self records: packedName with: originalsName do: [ :packed :original | (Brotli decompress: packed) = original ]
]

{ #category : 'checks' }
BrotliCheck >> readInPieces: packedName comparedTo: originalsName [
	"The same with a stream. It takes pieces of different sizes, and gives pieces of other sizes."

	| random |
	random := Random seed: 1.
	^ self records: packedName with: originalsName do: [ :packed :original |
			  | stream position isRight |
			  stream := BrotliReadStream on: packed readStream pieceSize: 1 << (random nextInteger: 17) - 1.
			  position := 0.
			  isRight := true.
			  [ isRight and: [ stream atEnd not ] ] whileTrue: [
					  | piece |
					  piece := stream next: (random nextInteger: 100000).
					  isRight := position + piece size <= original size and: [
						             piece = (original copyFrom: position + 1 to: position + piece size) ].
					  position := position + piece size ].
			  isRight and: [ position = original size ] ]
]

{ #category : 'private' }
BrotliCheck >> records: firstName with: secondName do: aBlock [
	"The block tells if two records with the same number are right together."

	| slowest |
	slowest := 0.
	firstName asFileReference binaryReadStreamDo: [ :first |
			secondName asFileReference binaryReadStreamDo: [ :second |
					[ first atEnd ] whileFalse: [
							| one other time |
							one := self nextRecordOf: first.
							other := self nextRecordOf: second.
							time := [ self note: [ aBlock value: one value: other ] ] millisecondsToRun.
							slowest := slowest max: time ].
					second atEnd ifFalse: [ self addProblem: 'the second file has more records' ] ] ].
	report << ('{1} records, the slowest took {2} ms, {3} wrong' format: {
			 count.
			 slowest.
			 wrong }).
	^ report contents
]

{ #category : 'checks' }
BrotliCheck >> write: originalsName to: packedName level: anInteger [
	"The scripts tell if the reference reads what Pharo writes here."

	^ self write: originalsName to: packedName using: [ :original | Brotli compress: original level: anInteger ]
]

{ #category : 'private' }
BrotliCheck >> write: originalsName to: packedName using: aBlock [

	| slowest total |
	slowest := total := 0.
	packedName asFileReference ensureDelete.
	originalsName asFileReference binaryReadStreamDo: [ :originals |
			packedName asFileReference binaryWriteStreamDo: [ :output |
					[ originals atEnd ] whileFalse: [
							| original packed time |
							original := self nextRecordOf: originals.
							time := [
								        self note: [
										        packed := #[  ].
										        packed := aBlock value: original.
										        true ] ] millisecondsToRun.
							slowest := slowest max: time.
							total := total + time.
							output
								nextPutAll: ((ByteArray new: 4)
										 unsignedLongAt: 1 put: packed size bigEndian: false;
										 yourself);
								nextPutAll: packed ] ] ].
	report << ('{1} records in {2} ms, the slowest took {3} ms, {4} wrong' format: {
			 count.
			 total.
			 slowest.
			 wrong }).
	^ report contents
]

{ #category : 'checks' }
BrotliCheck >> writeInPieces: originalsName to: packedName level: anInteger [
	"The same with a stream that gets pieces of different sizes, and that is flushed now and then."

	| random |
	random := Random seed: 1.
	^ self write: originalsName to: packedName using: [ :original |
			  ByteArray streamContents: [ :bytes |
					  | stream position |
					  stream := BrotliWriteStream on: bytes level: anInteger.
					  position := 0.
					  [ position < original size ] whileTrue: [
							  | size |
							  size := (random nextInteger: 100000) min: original size - position.
							  stream next: size putAll: original startingAt: position + 1.
							  position := position + size.
							  (random nextInteger: 10) = 1 ifTrue: [ stream flush ] ].
					  stream finish ] ]
]
