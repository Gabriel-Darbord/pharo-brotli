Class {
	#name : 'BrotliMetaBlockWriterTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliMetaBlockWriterTest >> bytes [
	"Numbers as text, and then small numbers as bytes, so that one code would be bad for both."

	| random |
	random := Random seed: 3.
	^ ByteArray streamContents: [ :stream |
			  2 timesRepeat: [
					  2000 timesRepeat: [ stream nextPutAll: (random nextInteger: 100000) printString asByteArray ].
					  20000 timesRepeat: [ stream nextPut: (random nextInteger: 9) ] ] ]
]

{ #category : 'private' }
BrotliMetaBlockWriterTest >> pack: bytes simple: isSimple thorough: isThorough [

	| output matcher |
	output := BrotliBitWriter new.
	output write: 0 width: 1.
	matcher := (BrotliMatcher ofLevel: 2) window: 65520.
	matcher
		buffer: bytes;
		findFrom: 0 to: bytes size.
	(BrotliMetaBlockWriter on: output)
		isSimple: isSimple;
		isThorough: isThorough;
		write: matcher commands
		of: bytes
		from: 0
		to: bytes size
		isLast: true.
	output fillByte.
	^ output contents
]

{ #category : 'tests' }
BrotliMetaBlockWriterTest >> testBlocks [
	"The same commands, with more and more codes."

	| bytes simple normal thorough |
	bytes := self bytes.
	simple := self pack: bytes simple: true thorough: false.
	normal := self pack: bytes simple: false thorough: false.
	thorough := self pack: bytes simple: false thorough: true.
	{
		simple.
		normal.
		thorough } do: [ :each | self assert: (Brotli decompress: each) equals: bytes ].
	self assert: normal size < simple size.
	self assert: thorough size <= normal size
]

{ #category : 'tests' }
BrotliMetaBlockWriterTest >> testStored [

	| output |
	output := BrotliBitWriter new.
	output write: 0 width: 1.
	(BrotliMetaBlockWriter on: output) writeStored: #[ 1 2 3 4 5 ] from: 1 to: 4.
	output
		write: 3 width: 2;
		fillByte.
	self assert: (Brotli decompress: output contents) equals: #[ 2 3 4 ]
]
