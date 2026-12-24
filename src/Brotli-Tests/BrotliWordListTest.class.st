Class {
	#name : 'BrotliWordListTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Dictionary',
	#package : 'Brotli-Tests',
	#tag : 'Dictionary'
}

{ #category : 'tests' }
BrotliWordListTest >> testBuiltIn [

	| words |
	words := BrotliWordList builtIn.
	self assert: words bytes size equals: 122784.
	self assert: words lengths equals: (4 to: 24) asArray.
	self assert: (words countOfLength: 4) equals: 1024.
	self assert: (words countOfLength: 25) equals: 0
]

{ #category : 'tests' }
BrotliWordListTest >> testBuiltInIsTheOneOfTheRfc [
	"RFC 7932, appendix A, gives this checksum."

	self assert: (CRC crc32FromCollection: BrotliWordList builtIn bytes) equals: 16r5136CB04
]

{ #category : 'tests' }
BrotliWordListTest >> testCleanUp [

	| words |
	words := BrotliWordList builtIn.
	self assert: BrotliWordList builtIn identicalTo: words.
	BrotliWordList cleanUp.
	self deny: BrotliWordList builtIn identicalTo: words.
	self assert: BrotliWordList builtIn bytes equals: words bytes
]

{ #category : 'tests' }
BrotliWordListTest >> testWords [

	| words |
	words := BrotliWordList builtIn.
	self assert: (words wordAt: 0 length: 4) equals: 'time' asByteArray.
	self assert: (words wordAt: 1 length: 4) equals: 'down' asByteArray
]
