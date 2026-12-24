Class {
	#name : 'BrotliTransformTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Dictionary',
	#package : 'Brotli-Tests',
	#tag : 'Dictionary'
}

{ #category : 'private' }
BrotliTransformTest >> change: aString with: operation [

	^ self change: aString with: operation parameter: 0
]

{ #category : 'private' }
BrotliTransformTest >> change: aString with: operation parameter: parameter [

	| transform |
	transform := BrotliTransform
		             prefix: ''
		             operation: operation
		             suffix: ''
		             parameter: parameter.
	^ (transform valueFor: aString utf8Encoded) utf8Decoded
]

{ #category : 'tests' }
BrotliTransformTest >> testBuiltIn [

	| all |
	all := BrotliTransform builtIn.
	self assert: all size equals: 121.
	self assert: (all at: 1) operation equals: 0.
	self assert: ((all at: 2) valueFor: 'word' asByteArray) equals: 'word ' asByteArray.
	self assert: ((all at: 121) valueFor: 'word' asByteArray) equals: ' Word=''' asByteArray
]

{ #category : 'tests' }
BrotliTransformTest >> testBuiltInIsTheOneOfTheRfc [
	"RFC 7932, appendix B, gives the size and the checksum of all transformations, written with other numbers for the operations."

	| bytes |
	bytes := ByteArray streamContents: [ :stream |
			         BrotliTransform builtIn do: [ :each |
					         | operation |
					         operation := each operation.
					         stream
						         nextPutAll: each prefix;
						         nextPut: 0;
						         nextPut: (operation = 0
								          ifTrue: [ 0 ]
								          ifFalse: [
										          operation < 10
											          ifTrue: [ operation + 11 ]
											          ifFalse: [ operation - 9 ] ]);
						         nextPutAll: each suffix;
						         nextPut: 0 ] ].
	self assert: bytes size equals: 648.
	self assert: (CRC crc32FromCollection: bytes) equals: 16r3D965F81
]

{ #category : 'tests' }
BrotliTransformTest >> testCapitals [

	self assert: (self change: 'word' with: 10) equals: 'Word'.
	self assert: (self change: 'word' with: 11) equals: 'WORD'.
	self assert: (self change: 'a1{z' with: 11) equals: 'A1{Z'.
	self assert: (self change: 'élan' with: 10) equals: 'Élan'
]

{ #category : 'tests' }
BrotliTransformTest >> testCapitalsAtTheEndOfAWord [
	"A word can end in the middle of a character. Nothing after the word changes."

	| transform |
	transform := BrotliTransform prefix: '' operation: 11 suffix: 'ab'.
	self assert: (transform valueFor: #[ 195 ]) equals: #[ 195 97 98 ].
	self assert: (transform valueFor: #[ 227 129 ]) equals: #[ 227 129 97 98 ].
	self assert: (transform valueFor: #[ 227 129 130 ]) equals: #[ 227 129 135 97 98 ]
]

{ #category : 'tests' }
BrotliTransformTest >> testOmit [

	self assert: (self change: 'word' with: 1) equals: 'wor'.
	self assert: (self change: 'word' with: 3) equals: 'w'.
	self assert: (self change: 'word' with: 9) equals: ''.
	self assert: (self change: 'word' with: 12) equals: 'ord'.
	self assert: (self change: 'word' with: 14) equals: 'd'.
	self assert: (self change: 'word' with: 20) equals: ''
]

{ #category : 'tests' }
BrotliTransformTest >> testPrefixAndSuffix [

	| transform |
	transform := BrotliTransform prefix: ' ' operation: 10 suffix: ', '.
	self assert: (transform valueFor: 'time' asByteArray) equals: ' Time, ' asByteArray
]

{ #category : 'tests' }
BrotliTransformTest >> testShift [
	"RFC 9841, section 3.1.2: the parameter is added to the code point."

	self assert: (self change: 'abc' with: 21 parameter: 1) equals: 'bbc'.
	self assert: (self change: 'abc' with: 22 parameter: 1) equals: 'bcd'.
	self assert: (self change: 'bcd' with: 22 parameter: 65535) equals: 'abc'.
	self assert: (self change: 'абв' with: 22 parameter: 1) equals: 'бвг'.
	self assert: (self change: '一丁' with: 22 parameter: 1) equals: '丁丂'
]
