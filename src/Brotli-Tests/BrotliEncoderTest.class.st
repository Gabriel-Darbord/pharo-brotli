Class {
	#name : 'BrotliEncoderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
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

{ #category : 'private' }
BrotliEncoderTest >> assertComesBack: bytes [

	1 to: 4 do: [ :level | self assert: (Brotli decompress: (Brotli compress: bytes level: level)) equals: bytes ]
]

{ #category : 'accessing' }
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
BrotliEncoderTest >> testDictionary [
	"What is in the dictionary need not be in the result."

	| dictionary bytes |
	bytes := self randomBytes: 300.
	dictionary := BrotliDictionary prefix: (self randomBytes: 5000) , bytes , (self randomBytes: 1000).
	1 to: 4 do: [ :level |
			| packed |
			packed := Brotli compress: bytes level: level dictionary: dictionary.
			self assert: packed size < 15.
			self assert: (Brotli decompress: packed dictionary: dictionary) equals: bytes ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testDictionaryAndDataTogether [
	"A copy cannot begin in the dictionary and end in the data. The end of one and the beginning of the other look like such a copy."

	| part dictionary bytes |
	part := self randomBytes: 40.
	0 to: 40 do: [ :size |
			dictionary := BrotliDictionary prefix: (part first: size).
			bytes := (part allButFirst: size) , part , part , #[ 1 2 ].
			1 to: 4 do: [ :level |
					self
						assert: (Brotli decompress: (Brotli compress: bytes level: level dictionary: dictionary) dictionary: dictionary)
						equals: bytes ] ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testDictionaryIsForgotten [
	"So much data that the bytes of the dictionary leave the buffer."

	| dictionary bytes encoder |
	dictionary := BrotliDictionary prefix: (self randomBytes: 5000).
	bytes := self randomBytes: 1000.
	encoder := BrotliEncoder new.
	encoder
		level: 1;
		windowWidth: 16;
		dictionary: dictionary.
	3000 timesRepeat: [ encoder nextPutAll: bytes ].
	encoder
		nextPutAll: (dictionary prefix first: 500);
		finish.
	self assert: (Brotli decompress: encoder contents dictionary: dictionary) equals: (ByteArray streamContents: [ :stream |
				 3000 timesRepeat: [ stream nextPutAll: bytes ].
				 stream nextPutAll: (dictionary prefix first: 500) ])
]

{ #category : 'tests' }
BrotliEncoderTest >> testDictionaryLargerThanTheWindow [
	"All of it can be reached as long as the data is not larger than the window."

	| prefix dictionary bytes |
	prefix := self randomBytes: 20000.
	dictionary := BrotliDictionary prefix: prefix.
	bytes := (prefix first: 500) , (ByteArray new: 3000) , (prefix first: 500) , (prefix copyFrom: 7000 to: 8000).
	1 to: 4 do: [ :level |
			| encoder |
			encoder := BrotliEncoder new.
			encoder
				level: level;
				windowWidth: 10;
				dictionary: dictionary.
			bytes do: [ :byte | encoder nextPut: byte ].
			encoder finish.
			self assert: (Brotli decompress: encoder contents dictionary: dictionary) equals: bytes ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testLargeWindow [

	| encoder stream |
	encoder := BrotliEncoder new.
	self
		should: [ encoder windowWidth: 25 ]
		raise: Error
		whoseDescriptionIncludes: 'from 10 to 24'
		description: 'a large window that is not allowed'.
	encoder
		allowsLargeWindow: true;
		windowWidth: 30;
		nextPutAll: self text;
		finish.
	self should: [ Brotli decompress: encoder contents ] raise: BrotliError.
	stream := BrotliReadStream onBytes: encoder contents.
	stream allowsLargeWindow: true.
	self assert: stream upToEnd equals: self text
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
BrotliEncoderTest >> testNothingAfterFinish [

	| encoder packed |
	encoder := BrotliEncoder new.
	encoder writeAll: #[ 1 2 3 ].
	packed := encoder contents.
	{
		[ encoder nextPut: 4 ].
		[ encoder nextPutAll: #[ 4 ] ].
		[ encoder writeAll: #[ 4 ] ] } do: [ :block |
			self
				should: block
				raise: Error
				whoseDescriptionIncludes: 'after the end'
				description: 'the byte would be lost' ].
	encoder
		flush;
		finish.
	self assert: encoder contents equals: packed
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
	"The blocks and contexts of the upper levels are left out where their description is too long."

	| bytes |
	bytes := self text first: 300.
	self assert: (Brotli compress: bytes level: 3) size <= (Brotli compress: bytes level: 2) size.
	self assertComesBack: bytes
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

{ #category : 'tests' }
BrotliEncoderTest >> testWordsOfTheUser [
	"Without the word, the ten bytes take fourteen."

	| widths vocabulary dictionary |
	widths := (ByteArray new: 32)
		          at: 11 put: 1;
		          yourself.
	vocabulary := BrotliVocabulary
		              words: (BrotliWordList bytes: 'qzxjvkwqzyvwxqzkjvyw' asByteArray widths: widths)
		              transforms: { (BrotliTransform prefix: '' operation: 0 suffix: '') }.
	dictionary := BrotliDictionary prefix: #[  ] vocabularies: { vocabulary } contextMap: nil.
	#( 3 4 ) do: [ :level |
			| packed |
			packed := Brotli compress: 'vwxqzkjvyw' asByteArray level: level dictionary: dictionary.
			self assert: packed size equals: 9.
			self assert: (Brotli decompress: packed dictionary: dictionary) utf8Decoded equals: 'vwxqzkjvyw' ]
]

{ #category : 'data' }
BrotliEncoderTest >> text [
	"The comments of all classes in this package."

	| classes |
	classes := Brotli package definedClasses asSortedCollection: [ :one :other | one name < other name ].
	^ (String streamContents: [ :stream | classes do: [ :each | stream nextPutAll: each comment ] ]) asByteArray
]

{ #category : 'private' }
BrotliEncoderTest >> windowWidthOf: packed [

	| decoder |
	decoder := BrotliDecoder onBytes: packed.
	decoder next.
	^ ((decoder instVarNamed: #windowSize) + 16) highBit - 1
]
