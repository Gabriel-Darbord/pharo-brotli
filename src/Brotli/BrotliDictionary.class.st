"
I am what a reader and a writer know before the first byte.

`BrotliDictionary builtIn` has the words of RFC 7932, and nothing else. All Brotli data uses it, unless both sides agree on another one.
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

	^ self
		  prefix: aByteArray
		  vocabularies: { (BrotliVocabulary words: BrotliWordList builtIn transforms: BrotliTransform builtIn) }
		  contextMap: nil
]

{ #category : 'instance creation' }
BrotliDictionary class >> prefix: aByteArray vocabularies: aCollection contextMap: anotherByteArray [

	^ self new setPrefix: aByteArray vocabularies: aCollection contextMap: anotherByteArray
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
