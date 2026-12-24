"
I compare Pharo with the reference implementation on many inputs. The inputs and what the reference makes of them are in files that the scripts in the folder `checks` write. Read `docs/development.md` to run everything.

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

{ #category : 'private' }
BrotliCheck >> dictionaryFrom: aRecord [
	"The first byte says 1 for the format of RFC 9841, and 4 if the reference refuses the dictionary. Then there must be an error here too, and the data has no dictionary."

	| content |
	content := aRecord allButFirst.
	(aRecord first bitAnd: 4) = 0 ifTrue: [
			^ (aRecord first bitAnd: 1) = 0
				  ifTrue: [ BrotliDictionary prefix: content ]
				  ifFalse: [ BrotliDictionary serialized: content ] ].
	[ BrotliDictionary serialized: content ]
		on: BrotliError
		do: [ ^ BrotliDictionary builtIn ].
	self addProblem: 'the reference refuses this dictionary'.
	^ BrotliDictionary builtIn
]

{ #category : 'private' }
BrotliCheck >> does: aStream signalAgain: anError [
	"There is no second error if only something after the data was wrong. Then the stream stays at its end."

	| position |
	position := aStream position.
	2 timesRepeat: [
			| description |
			description := [ (aStream next: 100) ifEmpty: [ 'after the end' ] ifNotEmpty: [ 'more bytes' ] ]
				               on: BrotliError
				               do: [ :error | error description ].
			(anError description includesSubstring: description) ifFalse: [ ^ false ] ].
	^ aStream position = position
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

	^ self
		  recordsOf: {
				  damagedName.
				  verdictsName }
		  do: [ :records |
				  | result |
				  result := [ '1' asByteArray , (Brotli decompress: records first maximumSize: 1 << 26) ]
					            on: BrotliError
					            do: [ #[  ] ].
				  result = records second ]
]

{ #category : 'checks' }
BrotliCheck >> judgeInPieces: damagedName comparedTo: verdictsName [
	"The same with a stream, and with somebody who reads on after an error. The same error must come again, and no more bytes."

	| random |
	random := Random seed: 1.
	^ self
		  recordsOf: {
				  damagedName.
				  verdictsName }
		  do: [ :records |
				  | stream result |
				  stream := BrotliReadStream on: records first readStream pieceSize: (random nextInteger: 300).
				  stream maximumSize: 1 << 26.
				  result := [
					            | size |
					            size := random nextInteger: 5000.
					            ByteArray streamContents: [ :bytes |
							            bytes nextPut: 49.
							            [ stream atEnd ] whileFalse: [ bytes nextPutAll: (stream next: size) ].
							            stream checkNothingFollows ] ]
					            on: BrotliError
					            do: [ :error | (self does: stream signalAgain: error) ifTrue: [ #[  ] ] ].
				  result = records second ]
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

	^ self
		  recordsOf: {
				  packedName.
				  originalsName }
		  do: [ :records | (Brotli decompress: records first) = records second ]
]

{ #category : 'checks' }
BrotliCheck >> read: packedName comparedTo: originalsName dictionaries: dictionariesName [
	"The same with dictionaries of the user. Some of the data has a large window."

	^ self
		  recordsOf: {
				  packedName.
				  originalsName.
				  dictionariesName }
		  do: [ :records |
				  | stream |
				  stream := (BrotliReadStream onBytes: records first)
					            allowsLargeWindow: (records third first bitAnd: 2) > 0;
					            dictionary: (self dictionaryFrom: records third);
					            yourself.
				  stream upToEnd = records second ]
]

{ #category : 'checks' }
BrotliCheck >> read: packedName repeats: originalName [
	"The packed file has the original again and again, and can be much larger than the memory. Tell how much the memory of the image grew."

	| before most total time |
	Smalltalk garbageCollect.
	before := most := Smalltalk vm memorySize.
	total := 0.
	time := [
		        packedName asFileReference binaryReadStreamDo: [ :packed |
				        originalName asFileReference binaryReadStreamDo: [ :original |
						        | stream |
						        stream := BrotliReadStream on: packed.
						        [ stream atEnd ] whileFalse: [
								        | piece |
								        original atEnd ifTrue: [ original position: 0 ].
								        piece := original next: 65536.
								        piece := piece first: (piece size min: 1 << 30 - total).
								        (stream next: piece size) = piece ifFalse: [ ^ 'The bytes are different after {1}' format: { total } ].
								        total := total + piece size.
								        most := most max: Smalltalk vm memorySize ] ] ] ] timeToRun.
	^ '{1} bytes in {2}, and the memory grew by {3} bytes' format: {
			  total.
			  time.
			  (most - before) }
]

{ #category : 'checks' }
BrotliCheck >> readInPieces: packedName comparedTo: originalsName [
	"The same with a stream. It takes pieces of different sizes, and gives pieces of other sizes."

	| random |
	random := Random seed: 1.
	^ self
		  recordsOf: {
				  packedName.
				  originalsName }
		  do: [ :records |
				  | original stream position isRight |
				  original := records second.
				  stream := BrotliReadStream on: records first readStream pieceSize: 1 << (random nextInteger: 17) - 1.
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
BrotliCheck >> recordsOf: names do: aBlock [
	"The block gets an array with a record of each file, and tells if they are right together."

	| streams slowest |
	slowest := 0.
	streams := names collect: [ :name | name asFileReference binaryReadStream ].
	[
		[ streams first atEnd ] whileFalse: [
				| records time |
				records := streams collect: [ :stream | self nextRecordOf: stream ].
				time := [ self note: [ aBlock value: records ] ] millisecondsToRun.
				slowest := slowest max: time ].
		(streams allSatisfy: [ :stream | stream atEnd ]) ifFalse: [ self addProblem: 'the files do not have the same number of records' ] ]
		ensure: [ streams do: [ :stream | stream close ] ].
	report << ('{1} records, the slowest took {2} ms, {3} wrong' format: {
			 count.
			 slowest.
			 wrong }).
	^ report contents
]

{ #category : 'checks' }
BrotliCheck >> write: originalsName to: packedName level: anInteger [
	"The scripts tell if the reference reads what Pharo writes here."

	^ self writeRecordsOf: { originalsName } to: packedName using: [ :records | Brotli compress: records first level: anInteger ]
]

{ #category : 'checks' }
BrotliCheck >> write: originalsName to: packedName level: anInteger dictionaries: dictionariesName [
	"The same with dictionaries of the user."

	^ self
		  writeRecordsOf: {
				  originalsName.
				  dictionariesName }
		  to: packedName
		  using: [ :records |
				  | encoder isLarge |
				  isLarge := (records second first bitAnd: 2) > 0.
				  encoder := BrotliEncoder new.
				  encoder
					  level: anInteger;
					  allowsLargeWindow: isLarge;
					  windowWidth: (isLarge
							   ifTrue: [ 25 + (records first size \\ 6) ]
							   ifFalse: [ 10 + (records first size \\ 15) ]);
					  dictionary: (self dictionaryFrom: records second);
					  nextPutAll: records first;
					  finish.
				  encoder contents ]
]

{ #category : 'checks' }
BrotliCheck >> writeInPieces: originalsName to: packedName level: anInteger [
	"The same with a stream that gets pieces of different sizes, and that is flushed now and then."

	| random |
	random := Random seed: 1.
	^ self writeRecordsOf: { originalsName } to: packedName using: [ :records |
			  ByteArray streamContents: [ :bytes |
					  | original stream position |
					  original := records first.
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

{ #category : 'private' }
BrotliCheck >> writeRecordsOf: names to: packedName using: aBlock [
	"The block answers the bytes of the new record. After an error, that record is empty."

	packedName asFileReference ensureDelete.
	^ packedName asFileReference binaryWriteStreamDo: [ :output |
			  self recordsOf: names do: [ :records |
					  | packed |
					  packed := [ aBlock value: records ]
						            on: Error
						            do: [ :error |
								            self addProblem: error description.
								            #[  ] ].
					  output
						  nextPutAll: ((ByteArray new: 4)
								   unsignedLongAt: 1 put: packed size bigEndian: false;
								   yourself);
						  nextPutAll: packed.
					  true ] ]
]
