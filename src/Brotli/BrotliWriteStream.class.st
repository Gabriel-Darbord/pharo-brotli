"
I am a stream that writes Brotli to another binary stream.

	bytes := ByteArray streamContents: [ :binaryStream |
		(BrotliWriteStream on: binaryStream)
			nextPutAll: 'A long page' utf8Encoded;
			finish ].
	(Brotli decompress: bytes) utf8Decoded. ""'A long page'""

`on:level:` chooses another level, see `BrotliEncoder`.

The bytes reach the other stream when there are enough of them for a meta-block. `flush` sends all of them at once, so that a reader can give them already. `finish` writes the end, which must be there. `close` also closes the other stream.
"
Class {
	#name : 'BrotliWriteStream',
	#superclass : 'Object',
	#instVars : [
		'stream',
		'encoder',
		'isFinished'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
BrotliWriteStream class >> new [

	self error: 'Use on:'
]

{ #category : 'instance creation' }
BrotliWriteStream class >> on: aBinaryStream [

	^ self on: aBinaryStream level: BrotliEncoder defaultLevel
]

{ #category : 'instance creation' }
BrotliWriteStream class >> on: aBinaryStream encoder: aBrotliEncoder [
	"The encoder can have another window, or a dictionary."

	^ self basicNew initialize setStream: aBinaryStream encoder: aBrotliEncoder
]

{ #category : 'instance creation' }
BrotliWriteStream class >> on: aBinaryStream level: anInteger [
	"From 1, the fastest, to 4, the smallest. See BrotliEncoder."

	^ self on: aBinaryStream encoder: (BrotliEncoder new level: anInteger)
]

{ #category : 'open/close' }
BrotliWriteStream >> close [

	self finish.
	stream close
]

{ #category : 'open/close' }
BrotliWriteStream >> finish [
	"Write the end, but keep the other stream open."

	isFinished ifTrue: [ ^ self ].
	isFinished := true.
	encoder finish.
	self writeOutput
]

{ #category : 'open/close' }
BrotliWriteStream >> flush [
	"Send all bytes, so that a reader can give them already. Use it when somebody waits for them: each time costs a few bytes, and the data is packed less well."

	encoder flush.
	self writeOutput.
	stream flush
]

{ #category : 'initialization' }
BrotliWriteStream >> initialize [

	super initialize.
	isFinished := false
]

{ #category : 'testing' }
BrotliWriteStream >> isBinary [

	^ true
]

{ #category : 'writing' }
BrotliWriteStream >> next: count putAll: aByteArray startingAt: start [

	encoder next: count putAll: aByteArray startingAt: start.
	self writeOutput
]

{ #category : 'writing' }
BrotliWriteStream >> nextPut: aByte [

	encoder nextPut: aByte.
	self writeOutput.
	^ aByte
]

{ #category : 'writing' }
BrotliWriteStream >> nextPutAll: aByteArray [

	self next: aByteArray size putAll: aByteArray startingAt: 1.
	^ aByteArray
]

{ #category : 'initialization' }
BrotliWriteStream >> setStream: aBinaryStream encoder: aBrotliEncoder [

	stream := aBinaryStream.
	encoder := aBrotliEncoder
]

{ #category : 'private' }
BrotliWriteStream >> writeOutput [

	encoder output flushTo: stream
]
