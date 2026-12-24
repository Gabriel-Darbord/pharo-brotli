Class {
	#name : 'BrotliEncoderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'tests' }
BrotliEncoderTest >> assert: bytes comesBackFrom: windowWidth level: level [

	| encoder |
	encoder := BrotliEncoder new.
	encoder
		level: level;
		windowWidth: windowWidth;
		nextPutAll: bytes;
		finish.
	self assert: (self windowWidthOf: encoder contents) equals: windowWidth.
	self assert: (Brotli decompress: encoder contents) = bytes
]

{ #category : 'tests' }
BrotliEncoderTest >> assertComesBack: bytes [

	1 to: 4 do: [ :level | self assert: (Brotli decompress: (Brotli compress: bytes level: level)) equals: bytes ]
]

{ #category : 'tests' }
BrotliEncoderTest >> defaultTimeLimit [

	^ 2 minutes
]

{ #category : 'private' }
BrotliEncoderTest >> randomBytes: size [

	| random |
	random := Random seed: size.
	^ (1 to: size) collect: [ :each | (random nextInteger: 256) - 1 ] as: ByteArray
]

{ #category : 'tests' }
BrotliEncoderTest >> testLevels [
	"Each one is smaller than the one before it."

	| text sizes |
	text := self text.
	sizes := (1 to: 4) collect: [ :level | (Brotli compress: text level: level) size ].
	sizes overlappingPairsDo: [ :one :other | self assert: other < one ].
	self assert: (Brotli compress: text) size equals: sizes third.
	#( 0 5 ) do: [ :level |
			self
				should: [ Brotli compress: text level: level ]
				raise: Error
				whoseDescriptionIncludes: 'from 1 to 4'
				description: 'a wrong level' ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testLongLengths [
	"The lengths from which on there is another code for literals and copies."

	#( 129 130 2113 2114 6209 6210 22593 22594 30000 ) do: [ :size |
			| bytes |
			bytes := (self randomBytes: size) collect: [ :each | each bitAnd: 15 ].
			self assertComesBack: bytes , bytes ].
	#( 9 10 133 134 2117 2118 70000 ) do: [ :size | self assertComesBack: (ByteArray new: size + 1 withAll: 7) , #[ 1 2 3 ] ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testPartsOfDifferentSorts [
	"Text, numbers and random bytes, so that several blocks are worth it."

	| bytes |
	bytes := ByteArray streamContents: [ :stream |
			         3 timesRepeat: [
					         stream nextPutAll: self text.
					         1 to: 5000 do: [ :each | stream nextPutAll: (each * each) printString asByteArray ].
					         stream nextPutAll: (self randomBytes: 10000) ] ].
	self assertComesBack: bytes
]

{ #category : 'tests' }
BrotliEncoderTest >> testRandomDataIsStored [
	"There is nothing to find, so that the result is only a few bytes larger."

	| bytes |
	bytes := self randomBytes: 70000.
	1 to: 4 do: [ :level | self assert: (Brotli compress: bytes level: level) size < (bytes size + 20) ].
	self assertComesBack: bytes
]

{ #category : 'tests' }
BrotliEncoderTest >> testReferenceFiles [

	BrotliReferenceFiles do: [ :packed :original | self assertComesBack: original ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testRepeatsAreFound [

	| bytes |
	bytes := self randomBytes: 10000.
	1 to: 4 do: [ :level | self assert: (Brotli compress: bytes , bytes level: level) size < 10500 ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testSmallData [

	self assert: (Brotli compress: #[  ]) equals: #[ 6 ].
	#( 1 2 3 4 5 7 8 15 16 17 100 127 128 129 300 ) do: [ :size |
			self assertComesBack: (ByteArray new: size withAll: 7).
			self assertComesBack: ((1 to: size) collect: [ :each | each \\ 256 ] as: ByteArray) ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testWindows [
	"The data is larger than the smaller windows. The place from which the buffer moves is after 1 MB. The last level takes long, so it writes only one of them."

	| part bytes |
	part := (self randomBytes: 3000) collect: [ :each | each bitAnd: 63 ].
	bytes := ByteArray streamContents: [ :stream | 500 timesRepeat: [ stream nextPutAll: part ] ].
	#( 10 11 16 17 18 22 24 ) do: [ :width | 1 to: 3 do: [ :level | self assert: bytes comesBackFrom: width level: level ] ].
	self assert: bytes comesBackFrom: 16 level: 4.
	self assert: (bytes first: 50000) comesBackFrom: 10 level: 4.
	#( 9 25 ) do: [ :width |
			self
				should: [ BrotliEncoder new windowWidth: width ]
				raise: Error
				whoseDescriptionIncludes: 'from 10 to 24'
				description: 'a wrong window' ]
]

{ #category : 'data' }
BrotliEncoderTest >> text [
	"The comments of all classes in this package."

	| classes |
	classes := Brotli package definedClasses asSortedCollection: [ :one :other | one name < other name ].
	^ (String streamContents: [ :stream | classes do: [ :each | stream nextPutAll: each comment ] ]) asByteArray
]

{ #category : 'tests' }
BrotliEncoderTest >> windowWidthOf: packed [

	| decoder |
	decoder := BrotliDecoder onBytes: packed.
	decoder next.
	^ ((decoder instVarNamed: #windowSize) + 16) highBit - 1
]
