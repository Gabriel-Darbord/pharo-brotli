"
I am what a reader and a writer know before the first byte.

`BrotliDictionary builtIn` has the words of RFC 7932, and nothing else. All Brotli data uses it, unless both sides agree on another one.

A dictionary of the user (RFC 9841) helps where many small texts are alike, or where the reader has an older version of the data. Both sides need the same one.

	| dictionary packed |
	dictionary := BrotliDictionary prefix: '{""name"": """", ""address"": """"}' asByteArray.
	packed := Brotli compress: '{""name"": ""Ada"", ""address"": ""London""}' asByteArray level: 3 dictionary: dictionary.
	(Brotli decompress: packed dictionary: dictionary) utf8Decoded

- `prefix`: bytes that are as if they were just before the data.
- `vocabularies`: words with transformations. Without a dictionary of the user there is only the built-in one.
- `contextMap`: for each of 64 contexts, the vocabulary that has the first addresses. Nil if that is always the first one.
"
Class {
	#name : 'BrotliDictionary',
	#superclass : 'Object',
	#instVars : [
		'prefix',
		'vocabularies',
		'contextMap'
	],
	#classVars : [
		'BuiltIn'
	],
	#category : 'Brotli-Dictionary',
	#package : 'Brotli',
	#tag : 'Dictionary'
}

{ #category : 'accessing' }
BrotliDictionary class >> builtIn [

	^ BuiltIn ifNil: [ BuiltIn := self prefix: #[  ] ]
]

{ #category : 'cleanup' }
BrotliDictionary class >> cleanUp [

	BuiltIn := nil
]

{ #category : 'accessing' }
BrotliDictionary class >> largestAddition [
	"A transformation adds at most 255 bytes before a word and 255 after it."

	^ 510
]

{ #category : 'instance creation' }
BrotliDictionary class >> prefix: aByteArray [
	"Answer a dictionary with these bytes and with the words that every reader knows. The writer can copy from the bytes as if they were just before the data."

	^ self prefix: aByteArray vocabularies: { BrotliVocabulary builtIn } contextMap: nil
]

{ #category : 'instance creation' }
BrotliDictionary class >> prefix: aByteArray vocabularies: aCollection contextMap: anotherByteArray [

	^ self new setPrefix: aByteArray vocabularies: aCollection contextMap: anotherByteArray
]

{ #category : 'instance creation' }
BrotliDictionary class >> serialized: aByteArray [
	"Read a dictionary in the format of RFC 9841, section 5. It can have its own words and transformations too. Signal a BrotliError if it is wrong."

	^ (BrotliDictionaryReader on: aByteArray) readDictionary
]

{ #category : 'accessing' }
BrotliDictionary >> firstVocabulary [
	"Its words have the first addresses, whatever is before them in the data. Nil if that depends on the data. A writer looks only for these words."

	^ contextMap ifNil: [ vocabularies first ] ifNotNil: [ nil ]
]

{ #category : 'accessing' }
BrotliDictionary >> prefix [
	"Bytes that are before the first byte of the data."

	^ prefix
]

{ #category : 'accessing' }
BrotliDictionary >> putAt: address length: length context: context into: target after: position ifAbsent: aBlock [
	"Write the word at this address, and answer the position of its last byte. After the addresses of the vocabulary for this context come those of the others, in their order."

	| first left count |
	left := address.
	first := self vocabularyInContext: context.
	count := first countOfLength: length.
	left < count ifTrue: [
			^ first
				  putAt: left
				  length: length
				  into: target
				  after: position ].
	left := left - count.
	vocabularies do: [ :each |
			each == first ifFalse: [
					count := each countOfLength: length.
					left < count ifTrue: [
							^ each
								  putAt: left
								  length: length
								  into: target
								  after: position ].
					left := left - count ] ].
	^ aBlock value
]

{ #category : 'initialization' }
BrotliDictionary >> setPrefix: aByteArray vocabularies: aCollection contextMap: anotherByteArray [

	prefix := aByteArray.
	vocabularies := aCollection.
	contextMap := anotherByteArray
]

{ #category : 'accessing' }
BrotliDictionary >> vocabularies [

	^ vocabularies
]

{ #category : 'accessing' }
BrotliDictionary >> vocabularyInContext: context [
	"Answer the vocabulary that has the first addresses in this context, a number from 0 to 63."

	^ vocabularies at: (contextMap ifNil: [ 1 ] ifNotNil: [ (contextMap at: context + 1) + 1 ])
]
