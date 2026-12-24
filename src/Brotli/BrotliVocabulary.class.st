"
I am a list of words together with the transformations that change them. Each word with each transformation has an address: first all words with the first transformation, then all words with the second one, and so on.

	(BrotliVocabulary builtIn valueAt: 0 length: 4) utf8Decoded. ""'time'""
	(BrotliVocabulary builtIn valueAt: 1024 length: 4) utf8Decoded. ""'time '""
"
Class {
	#name : 'BrotliVocabulary',
	#superclass : 'Object',
	#instVars : [
		'words',
		'transforms',
		'wordFinder'
	],
	#classVars : [
		'BuiltIn'
	],
	#category : 'Brotli-Dictionary',
	#package : 'Brotli',
	#tag : 'Dictionary'
}

{ #category : 'accessing' }
BrotliVocabulary class >> builtIn [
	"What every reader knows."

	^ BuiltIn ifNil: [ BuiltIn := self words: BrotliWordList builtIn transforms: BrotliTransform builtIn ]
]

{ #category : 'cleanup' }
BrotliVocabulary class >> cleanUp [

	BuiltIn := nil
]

{ #category : 'instance creation' }
BrotliVocabulary class >> words: aWordList transforms: aCollection [

	^ self new setWords: aWordList transforms: aCollection
]

{ #category : 'accessing' }
BrotliVocabulary >> countOfLength: length [
	"The number of addresses for words with so many bytes."

	^ (words countOfLength: length) * transforms size
]

{ #category : 'accessing' }
BrotliVocabulary >> putAt: address length: length into: target after: position [
	"Write the bytes at this address, and answer the position of the last one."

	| width |
	width := words widthOfLength: length.
	^ (transforms at: (address bitShift: 0 - width) + 1)
		  put: words bytes
		  from: (words startOf: (address bitAnd: (1 bitShift: width) - 1) length: length)
		  length: length
		  into: target
		  after: position
]

{ #category : 'initialization' }
BrotliVocabulary >> setWords: aWordList transforms: aCollection [

	words := aWordList.
	transforms := aCollection
]

{ #category : 'accessing' }
BrotliVocabulary >> transforms [

	^ transforms
]

{ #category : 'accessing' }
BrotliVocabulary >> valueAt: address length: length [
	"Answer the bytes at this address. `length` is the length of the word before it is changed."

	| result |
	result := ByteArray new: length + BrotliDictionary largestAddition.
	^ result copyFrom: 1 to: (self
			   putAt: address
			   length: length
			   into: result
			   after: 0)
]

{ #category : 'accessing' }
BrotliVocabulary >> wordFinder [
	"The tables with which a writer finds my words. I make them when somebody asks for the first time."

	^ wordFinder ifNil: [ wordFinder := BrotliWordFinder new setVocabulary: self ]
]

{ #category : 'accessing' }
BrotliVocabulary >> words [

	^ words
]
