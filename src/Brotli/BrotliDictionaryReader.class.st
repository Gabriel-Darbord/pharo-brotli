"
I read a dictionary in the format of RFC 9841, section 5.

	(BrotliDictionary serialized: #[ 16r91 0 3 97 98 99 0 0 ]) prefix. ""#[ 97 98 99 ]""

The bytes are: two bytes that never change, the bytes before the data, lists of words, lists of transformations, and then the vocabularies, which take one list of each kind. A number after the last list stands for the built-in one. Last, a map can say which vocabulary comes first after which bytes.

I do not read the container of RFC 9841, section 8, in which such a dictionary can be a part of the compressed file. The reference implementation does not read it either.

- `position`: how many bytes I have read.
"
Class {
	#name : 'BrotliDictionaryReader',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'position'
	],
	#category : 'Brotli-Dictionary',
	#package : 'Brotli',
	#tag : 'Dictionary'
}

{ #category : 'instance creation' }
BrotliDictionaryReader class >> on: aByteArray [

	^ self new setBytes: aByteArray
]

{ #category : 'reading' }
BrotliDictionaryReader >> next [

	^ (self next: 1) first
]

{ #category : 'reading' }
BrotliDictionaryReader >> next: count [

	position + count > bytes size ifTrue: [ self signalError: 'The dictionary ends too early' ].
	position := position + count.
	^ bytes copyFrom: position - count + 1 to: position
]

{ #category : 'reading' }
BrotliDictionaryReader >> readAffixes [
	"Answer an array of prefixes and suffixes. Each has its size before it. The last one is empty."

	| end affixes size |
	end := (self next: 2) unsignedShortAt: 1 bigEndian: false.
	end := end + position.
	affixes := OrderedCollection new.
	[
		size := self next.
		affixes add: (self next: size).
		position <= end and: [ size > 0 and: [ affixes size < 256 ] ] ] whileTrue.
	(position = end and: [ size = 0 ]) ifFalse: [ self signalError: 'The list of prefixes and suffixes is wrong' ].
	^ affixes
]

{ #category : 'reading' }
BrotliDictionaryReader >> readDictionary [

	| prefix wordLists transformLists |
	(self next: 2) = #[ 16r91 0 ] ifFalse: [
		self signalError: 'This is not a dictionary: it must begin with the bytes 91 and 00 (hexadecimal)' ].
	prefix := self next: self readPrefixSize.
	wordLists := (1 to: self readListCount) collect: [ :each | self readWords ].
	transformLists := (1 to: self readListCount) collect: [ :each | self readTransforms ].
	(wordLists isEmpty and: [ transformLists isEmpty ]) ifTrue: [ ^ BrotliDictionary prefix: prefix ].
	^ self
		  readVocabulariesOf: (wordLists copyWith: BrotliWordList builtIn)
		  with: (transformLists copyWith: BrotliTransform builtIn)
		  prefix: prefix
]

{ #category : 'reading' }
BrotliDictionaryReader >> readItemOf: aCollection [

	| index |
	index := self next.
	index < aCollection size ifFalse: [ self signalError: 'There is no list with this number' ].
	^ aCollection at: index + 1
]

{ #category : 'reading' }
BrotliDictionaryReader >> readListCount [

	| count |
	count := self next.
	count > 64 ifTrue: [ self signalError: 'There are more than 64 lists' ].
	^ count
]

{ #category : 'reading' }
BrotliDictionaryReader >> readPrefixSize [
	"Seven bits in each byte, the lowest ones first. The size has at most 32 bits."

	| size shift byte |
	size := shift := 0.
	[
		byte := self next.
		(shift = 28 and: [ byte > 15 ]) ifTrue: [ self signalError: 'The size of the prefix is too large' ].
		size := size + ((byte bitAnd: 127) bitShift: shift).
		shift := shift + 7.
		byte > 127 ] whileTrue.
	^ size
]

{ #category : 'reading' }
BrotliDictionaryReader >> readTransforms [

	| affixes rows hasParameters |
	affixes := self readAffixes.
	rows := (1 to: self next) collect: [ :each | self next: 3 ].
	rows do: [ :row |
			(row first < affixes size and: [ row second < 23 and: [ row third < affixes size ] ]) ifFalse: [
				self signalError: 'A transformation is wrong' ] ].
	hasParameters := rows anySatisfy: [ :row | row second > 20 ].
	^ rows collect: [ :row |
			  | parameter |
			  parameter := hasParameters
				               ifTrue: [ (self next: 2) unsignedShortAt: 1 bigEndian: false ]
				               ifFalse: [ 0 ].
			  (parameter > 0 and: [ row second < 21 ]) ifTrue: [ self signalError: 'This transformation has no parameter' ].
			  BrotliTransform
				  prefix: (affixes at: row first + 1)
				  operation: row second
				  suffix: (affixes at: row third + 1)
				  parameter: parameter ]
]

{ #category : 'reading' }
BrotliDictionaryReader >> readVocabulariesOf: wordLists with: transformLists prefix: aByteArray [

	| count vocabularies hasMap contextMap |
	count := self next.
	(count between: 1 and: 64) ifFalse: [ self signalError: 'The number of vocabularies is not from 1 to 64' ].
	vocabularies := (1 to: count) collect: [ :each |
			                | words |
			                words := self readItemOf: wordLists.
			                BrotliVocabulary words: words transforms: (self readItemOf: transformLists) ].
	hasMap := self next.
	hasMap > 1 ifTrue: [ self signalError: 'This byte is not 0 or 1' ].
	hasMap = 1 ifTrue: [
			contextMap := self next: 64.
			contextMap max < count ifFalse: [ self signalError: 'The context map has a vocabulary that is not there' ] ].
	^ BrotliDictionary prefix: aByteArray vocabularies: vocabularies contextMap: contextMap
]

{ #category : 'reading' }
BrotliDictionaryReader >> readWords [
	"A width for each length from 4 to 31, and then all words."

	| widths size |
	widths := #[ 0 0 0 0 ] , (self next: 28).
	widths max > 15 ifTrue: [ self signalError: 'There are too many words of one length' ].
	size := 0.
	widths withIndexDo: [ :width :index | width > 0 ifTrue: [ size := size + (index - 1 bitShift: width) ] ].
	^ BrotliWordList bytes: (self next: size) widths: widths
]

{ #category : 'reading' }
BrotliDictionaryReader >> setBytes: aByteArray [

	bytes := aByteArray.
	position := 0
]

{ #category : 'reading' }
BrotliDictionaryReader >> signalError: aString [

	^ BrotliError signal: aString atBit: position * 8
]
