"
I am a stream of the original bytes, and I read Brotli data from another binary stream.

	file := FileSystem memory / 'log.br'.
	file binaryWriteStreamDo: [ :stream | stream nextPutAll: (Brotli compress: 'A long log' utf8Encoded) ].
	file binaryReadStreamDo: [ :stream |
		(BrotliReadStream on: stream) upToEnd utf8Decoded ]

I keep only what the format needs: the window that the writer chose, and some more. With normal data this is at most 20 MB. So a file can be much larger than the memory.

For data from strangers, set a limit before the first read. More bytes than that signal a `BrotliLimitError`.

	(BrotliReadStream on: (Brotli compress: #[ 1 2 3 ]) readStream)
		maximumSize: 1000000;
		upToEnd

I take bytes from the other stream in pieces, so I can take more than the Brotli data has. If something comes after the data, use `on:pieceSize:` with a piece size of 1. It is slower, but then the other stream stops right after the data.

A piece size of 1 is also right for a connection on which the other side writes a part, flushes, and waits. `readSomeInto:startingAt:count:` gives what is there.
"
Class {
	#name : 'BrotliReadStream',
	#superclass : 'Stream',
	#instVars : [
		'source',
		'decoder'
	],
	#category : 'Brotli-Reading',
	#package : 'Brotli',
	#tag : 'Reading'
}

{ #category : 'instance creation' }
BrotliReadStream class >> on: aBinaryStream [

	^ self on: aBinaryStream pieceSize: 65536
]

{ #category : 'instance creation' }
BrotliReadStream class >> on: aBinaryStream pieceSize: anInteger [
	"Take so many bytes at a time. With 1, nothing after the end of the data is taken."

	^ self basicNew setSource: aBinaryStream pieceSize: anInteger
]

{ #category : 'instance creation' }
BrotliReadStream class >> onBytes: aByteArray [

	^ self on: aByteArray readStream
]

{ #category : 'options' }
BrotliReadStream >> allowsLargeWindow: aBoolean [
	"Large windows are an extension of the format, and are refused by default. Such data can need a gigabyte of memory."

	decoder allowsLargeWindow: aBoolean
]

{ #category : 'testing' }
BrotliReadStream >> atEnd [
	"This can wait for the source, because only the data tells where it ends."

	^ decoder atEnd
]

{ #category : 'testing' }
BrotliReadStream >> checkNothingFollows [
	"Read all bytes first. Then signal a BrotliError if the other stream has more bytes after the Brotli data."

	decoder checkNothingFollows
]

{ #category : 'open/close' }
BrotliReadStream >> close [

	source close
]

{ #category : 'testing' }
BrotliReadStream >> closed [

	^ source closed
]

{ #category : 'accessing' }
BrotliReadStream >> collectionSpecies [

	^ ByteArray
]

{ #category : 'options' }
BrotliReadStream >> dictionary: aBrotliDictionary [
	"Use the same dictionary as the writer."

	decoder dictionary: aBrotliDictionary
]

{ #category : 'testing' }
BrotliReadStream >> isBinary [

	^ true
]

{ #category : 'options' }
BrotliReadStream >> maximumSize: anInteger [
	"Signal a BrotliLimitError before the original gets more than so many bytes."

	decoder maximumSize: anInteger
]

{ #category : 'accessing' }
BrotliReadStream >> next [
	"Answer the next byte, or nil at the end."

	^ decoder next
]

{ #category : 'accessing' }
BrotliReadStream >> next: count [
	"Answer so many bytes, or all that are left if there are fewer."

	^ self next: count into: (ByteArray new: count)
]

{ #category : 'accessing' }
BrotliReadStream >> next: count into: aCollection [
	"Fill the collection, and answer it, or only its first part at the end."

	^ self next: count into: aCollection startingAt: 1
]

{ #category : 'accessing' }
BrotliReadStream >> next: count into: aCollection startingAt: start [

	| size |
	size := self readInto: aCollection startingAt: start count: count.
	^ size = count
		  ifTrue: [ aCollection ]
		  ifFalse: [ aCollection copyFrom: 1 to: start + size - 1 ]
]

{ #category : 'accessing' }
BrotliReadStream >> peek [
	"Answer the next byte but do not go on, or nil at the end."

	^ decoder peek
]

{ #category : 'accessing' }
BrotliReadStream >> position [
	"The number of bytes read from me."

	^ decoder position
]

{ #category : 'accessing' }
BrotliReadStream >> readInto: aCollection startingAt: start count: count [
	"Answer how many bytes there were. It is less than `count` only at the end."

	^ decoder readInto: aCollection startingAt: start count: count
]

{ #category : 'accessing' }
BrotliReadStream >> readSomeInto: aCollection startingAt: start count: count [
	"Answer how many bytes there were, at most `count`. Wait only for the first one. The answer is 0 only at the end."

	^ decoder readSomeInto: aCollection startingAt: start count: count
]

{ #category : 'initialization' }
BrotliReadStream >> setSource: aBinaryStream pieceSize: anInteger [

	self initialize.
	source := aBinaryStream.
	decoder := BrotliDecoder on: aBinaryStream pieceSize: anInteger
]

{ #category : 'accessing' }
BrotliReadStream >> skip: count [

	count timesRepeat: [ self next ifNil: [ ^ self ] ]
]

{ #category : 'accessing' }
BrotliReadStream >> upToEnd [

	^ decoder upToEnd
]

{ #category : 'accessing' }
BrotliReadStream >> wrappedStream [

	^ source
]
