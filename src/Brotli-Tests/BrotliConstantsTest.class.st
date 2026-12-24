Class {
	#name : 'BrotliConstantsTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Reading',
	#package : 'Brotli-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
BrotliConstantsTest >> testBlockLengths [

	self
		assert: (self valueOf: #BlockBases)
		equals: #( 1 5 9 13 17 25 33 41 49 65 81 97 113 145 177 209 241 305 369 497 753 1265 2289 4337 8433 16625 ).
	self assert: (self valueOf: #BlockWidths) last equals: 24
]

{ #category : 'tests' }
BrotliConstantsTest >> testCommands [
	"RFC 7932, section 5. Symbol 703 has the last insert code and the last copy code."

	self assert: ((self valueOf: #InsertBases) at: 1) equals: 0.
	self assert: ((self valueOf: #CopyBases) at: 1) equals: 2.
	self assert: ((self valueOf: #InsertBases) at: 704) equals: 22594.
	self assert: ((self valueOf: #InsertWidths) at: 704) equals: 24.
	self assert: ((self valueOf: #CopyBases) at: 704) equals: 2118.
	self assert: ((self valueOf: #CopyWidths) at: 704) equals: 24.
	self assert: ((self valueOf: #InsertBases) at: 385 + 8) equals: 1.
	self assert: ((self valueOf: #CopyBases) at: 385 + 8) equals: 70
]

{ #category : 'tests' }
BrotliConstantsTest >> testContexts [

	| last |
	last := self valueOf: #LastByteContexts.
	self assert: ((last at: 1) at: 201) equals: 200 \\ 64.
	self assert: ((last at: 2) at: 201) equals: 200 // 4.
	self assert: ((last at: 4) at: 256) equals: 7 * 8.
	(self valueOf: #ByteBeforeContexts) , last do: [ :table | self assert: table size equals: 256 ]
]

{ #category : 'tests' }
BrotliConstantsTest >> testContextsHaveTheChecksumsOfTheRfc [
	"RFC 7932, section 7.1"

	| last before |
	last := self valueOf: #LastByteContexts.
	before := self valueOf: #ByteBeforeContexts.
	self assert: (CRC crc32FromCollection: (last at: 3)) equals: 16r8E91EFB7.
	self assert: (CRC crc32FromCollection: (before at: 3)) equals: 16rD01A32F4.
	self assert: (CRC crc32FromCollection: (before at: 4)) equals: 16r0DD7A0D6
]

{ #category : 'private' }
BrotliConstantsTest >> valueOf: aSymbol [

	^ BrotliConstants classVarNamed: aSymbol
]
