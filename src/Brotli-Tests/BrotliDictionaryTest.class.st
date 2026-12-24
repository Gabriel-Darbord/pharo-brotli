Class {
	#name : 'BrotliDictionaryTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Dictionary',
	#package : 'Brotli-Tests',
	#tag : 'Dictionary'
}

{ #category : 'tests' }
BrotliDictionaryTest >> testAddresses [
	"First all words with the first transformation, then all words with the second one."

	| vocabulary |
	vocabulary := BrotliVocabulary builtIn.
	self assert: (vocabulary countOfLength: 4) equals: 1024 * 121.
	self assert: (vocabulary valueAt: 0 length: 4) equals: 'time' asByteArray.
	self assert: (vocabulary valueAt: 1024 length: 4) equals: 'time ' asByteArray.
	self assert: (vocabulary valueAt: 1025 length: 4) equals: 'down ' asByteArray
]

{ #category : 'tests' }
BrotliDictionaryTest >> testContextChoosesTheVocabulary [

	| map dictionary |
	map := (ByteArray new: 64)
		       at: 6 put: 1;
		       yourself.
	dictionary := BrotliDictionary
		              prefix: #[  ]
		              vocabularies: {
				              (self vocabularyOf: 'abcdefgh').
				              (self vocabularyOf: 'ABCDEFGH') }
		              contextMap: map.
	self assert: (self wordAt: 0 context: 0 in: dictionary) equals: 'abcd'.
	self assert: (self wordAt: 0 context: 5 in: dictionary) equals: 'ABCD'
]

{ #category : 'tests' }
BrotliDictionaryTest >> testOtherVocabulariesComeAfterTheFirst [

	| dictionary |
	dictionary := BrotliDictionary
		              prefix: #[  ]
		              vocabularies: {
				              (self vocabularyOf: 'abcdefgh').
				              (self vocabularyOf: 'ABCDEFGH') }
		              contextMap: nil.
	self assert: (self wordAt: 1 context: 0 in: dictionary) equals: 'efgh'.
	self assert: (self wordAt: 2 context: 0 in: dictionary) equals: 'ABCD'.
	self assert: (self wordAt: 3 context: 0 in: dictionary) equals: 'EFGH'.
	self assert: (self wordAt: 4 context: 0 in: dictionary) equals: nil
]

{ #category : 'private' }
BrotliDictionaryTest >> vocabularyOf: aString [
	"Two words of four letters, which stay as they are."

	| widths |
	widths := (ByteArray new: 32)
		          at: 5 put: 1;
		          yourself.
	^ BrotliVocabulary
		  words: (BrotliWordList bytes: aString asByteArray widths: widths)
		  transforms: { (BrotliTransform prefix: '' operation: 0 suffix: '') }
]

{ #category : 'private' }
BrotliDictionaryTest >> wordAt: address context: context in: aDictionary [

	| bytes |
	bytes := ByteArray new: 4.
	aDictionary
		putAt: address
		length: 4
		context: context
		into: bytes
		after: 0
		ifAbsent: [ ^ nil ].
	^ bytes utf8Decoded
]
