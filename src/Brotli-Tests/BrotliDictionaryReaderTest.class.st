"
I test the reading of dictionaries in the format of RFC 9841, section 5.
"
Class {
	#name : 'BrotliDictionaryReaderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Dictionary',
	#package : 'Brotli-Tests',
	#tag : 'Dictionary'
}

{ #category : 'private' }
BrotliDictionaryReaderTest >> assertError: aString in: aByteArray [

	self
		should: [ BrotliDictionary serialized: aByteArray ]
		raise: BrotliError
		whoseDescriptionIncludes: aString
		description: aString
]

{ #category : 'private' }
BrotliDictionaryReaderTest >> start: aString [
	"The two bytes that never change, and the bytes before the data."

	^ #[ 16r91 0 ] , { aString size } asByteArray , aString asByteArray
]

{ #category : 'tests' }
BrotliDictionaryReaderTest >> testContextMap [
	"The built-in lists have the number after the last list of the dictionary."

	| map dictionary |
	map := (ByteArray new: 64)
		       at: 3 put: 1;
		       yourself.
	dictionary := BrotliDictionary serialized: (self start: '') , self twoWords , #[ 0 2 0 0 1 0 1 ] , map.
	self assert: dictionary firstVocabulary isNil.
	self assert: ((dictionary vocabularyInContext: 0) valueAt: 0 length: 4) equals: 'word' asByteArray.
	self assert: ((dictionary vocabularyInContext: 2) valueAt: 0 length: 4) equals: 'time' asByteArray
]

{ #category : 'tests' }
BrotliDictionaryReaderTest >> testEveryCutIsAnError [

	| bytes |
	bytes := (self start: 'abc') , self twoWords , self transforms , #[ 1 0 0 1 ] , (ByteArray new: 64).
	BrotliDictionary serialized: bytes.
	0 to: bytes size - 1 do: [ :size | self should: [ BrotliDictionary serialized: (bytes first: size) ] raise: BrotliError ]
]

{ #category : 'tests' }
BrotliDictionaryReaderTest >> testLongPrefix [
	"The size has seven bits in each byte."

	| dictionary |
	dictionary := BrotliDictionary serialized: #[ 16r91 0 16rAC 2 ] , (ByteArray new: 300 withAll: 7) , #[ 0 0 ].
	self assert: dictionary prefix equals: (ByteArray new: 300 withAll: 7)
]

{ #category : 'tests' }
BrotliDictionaryReaderTest >> testOwnWords [

	| vocabulary |
	vocabulary := (BrotliDictionary serialized: (self start: '') , self twoWords , self transforms , #[ 1 0 0 0 ]) firstVocabulary.
	self assert: (vocabulary countOfLength: 4) equals: 4.
	self assert: (vocabulary valueAt: 1 length: 4) equals: 'list' asByteArray.
	self assert: (vocabulary valueAt: 2 length: 4) equals: 'Word! ' asByteArray.
	self assert: (vocabulary countOfLength: 5) equals: 0
]

{ #category : 'tests' }
BrotliDictionaryReaderTest >> testParameters [
	"Operation 21 adds the parameter to the first character."

	| transforms vocabulary |
	transforms := #[ 1 1 0 0 1 0 21 0 3 0 ].
	vocabulary := (BrotliDictionary serialized: (self start: '') , self twoWords , transforms , #[ 1 0 0 0 ]) firstVocabulary.
	self assert: (vocabulary valueAt: 0 length: 4) equals: 'zord' asByteArray
]

{ #category : 'tests' }
BrotliDictionaryReaderTest >> testPrefixOnly [

	| dictionary |
	dictionary := BrotliDictionary serialized: (self start: 'abc') , #[ 0 0 ].
	self assert: dictionary prefix equals: 'abc' asByteArray.
	self assert: dictionary firstVocabulary identicalTo: BrotliVocabulary builtIn
]

{ #category : 'tests' }
BrotliDictionaryReaderTest >> testWrongData [

	| start |
	start := self start: ''.
	self assertError: 'must begin with' in: #[ 1 2 3 ].
	self assertError: 'ends too early' in: #[ 16r91 ].
	self assertError: 'ends too early' in: (self start: 'abc').
	self assertError: 'too large' in: #[ 16r91 0 255 255 255 255 16 ].
	self assertError: 'more than 64' in: start , #[ 65 ].
	self assertError: 'too many words' in: start , #[ 1 16 ] , (ByteArray new: 27).
	self assertError: 'prefixes and suffixes' in: start , #[ 0 1 1 0 5 1 2 3 4 5 ].
	self assertError: 'A transformation' in: start , #[ 0 1 1 0 0 1 0 23 0 ].
	self assertError: 'no parameter' in: start , #[ 0 1 1 0 0 2 0 21 0 0 0 0 1 0 1 0 ].
	self assertError: 'number of vocabularies' in: start , self twoWords , #[ 0 0 ].
	self assertError: 'no list with this number' in: start , self twoWords , #[ 0 1 2 0 0 ].
	self assertError: 'not 0 or 1' in: start , self twoWords , #[ 0 1 0 0 2 ].
	self assertError: 'context map' in: start , self twoWords , #[ 0 1 0 0 1 ] , (ByteArray new: 64 withAll: 1)
]

{ #category : 'private' }
BrotliDictionaryReaderTest >> transforms [
	"A list with two transformations: nothing, and a capital at the beginning with '! ' at the end. The first two bytes are the size of the list of prefixes and suffixes."

	^ #[ 1 4 0 2 33 32 0 2 1 0 1 1 10 0 ]
]

{ #category : 'private' }
BrotliDictionaryReaderTest >> twoWords [
	"A list with two words of four bytes."

	^ #[ 1 1 ] , (ByteArray new: 27) , 'wordlist' asByteArray
]
