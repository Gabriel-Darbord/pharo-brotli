"
I find the words of the built-in dictionary in the data, also with a space before them, with one of the suffixes after them, with a capital, or without their last letters.

	finder := BrotliWordFinder builtIn.
	finder findAt: 0 in: 'Time, please' asByteArray upTo: 12 after: 0 betterThan: 0.
	finder bestLength. """"6, for 'Time, '""""

- `starts` and `entries`: for the hash of four bytes, all words that begin with them. An entry is `number * 32 + length`.
- `plain` and `spaced`: the transformations without a prefix, and those where it is a space. For each operation there is a list for each first byte of the suffix, from 1 on for the byte 0. The last item is the transformation without a suffix. A transformation is an array with its suffix and its number.

I am built when somebody asks for the first time, and keep about 200 KB. `BrotliWordFinder cleanUp` forgets me.
"
Class {
	#name : 'BrotliWordFinder',
	#superclass : 'Object',
	#instVars : [
		'words',
		'bytes',
		'starts',
		'entries',
		'plain',
		'spaced',
		'buffer',
		'base',
		'bestScore',
		'bestLength',
		'bestWordLength',
		'bestDistance'
	],
	#classVars : [
		'BuiltIn'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliWordFinder class >> builtIn [
	"Each writer needs its own copy, but they share the tables."

	BuiltIn ifNil: [ BuiltIn := BrotliWordFinder new setVocabulary: BrotliVocabulary builtIn ].
	^ self new setTablesOf: BuiltIn
]

{ #category : 'cleanup' }
BrotliWordFinder class >> cleanUp [

	BuiltIn := nil
]

{ #category : 'accessing' }
BrotliWordFinder >> bestDistance [

	^ bestDistance
]

{ #category : 'accessing' }
BrotliWordFinder >> bestLength [
	"How many bytes the best word gives, or 0."

	^ bestLength
]

{ #category : 'accessing' }
BrotliWordFinder >> bestScore [

	^ bestScore
]

{ #category : 'accessing' }
BrotliWordFinder >> bestWordLength [
	"The length of the word itself."

	^ bestWordLength
]

{ #category : 'private' }
BrotliWordFinder >> find: fourBytes operation: operation with: transforms at: position after: prefixLength upTo: limit [

	| slot |
	slot := self slotFor: fourBytes.
	(starts at: slot + 1) + 1 to: (starts at: slot + 2) do: [ :index |
			| entry length same start |
			entry := entries at: index.
			length := entry bitAnd: 31.
			start := words startOf: (entry bitShift: -5) length: length.
			same := self
				        sameAt: start
				        and: position
				        operation: operation
				        upTo: (length min: limit).
			same = length
				ifTrue: [
						self
							tryWord: entry
							with: (transforms at: operation + 1)
							at: position
							after: prefixLength
							upTo: limit ]
				ifFalse: [
						(operation = 0 and: [ same > 3 and: [ prefixLength = 0 ] ]) ifTrue: [
								self
									tryWord: entry
									cutTo: same
									at: position
									upTo: limit ] ] ]
]

{ #category : 'private' }
BrotliWordFinder >> findAll: transforms at: position after: prefixLength upTo: limit [
	"The words are in small letters mostly, so look for a capital at the beginning, or for capitals only, too."

	| fourBytes byte |
	fourBytes := buffer uint32AtOffset: position.
	self
		find: fourBytes
		operation: 0
		with: transforms
		at: position
		after: prefixLength
		upTo: limit.
	byte := buffer at: position + 1.
	(byte between: 65 and: 90) ifFalse: [ ^ self ].
	self
		find: fourBytes + 32
		operation: 10
		with: transforms
		at: position
		after: prefixLength
		upTo: limit.
	byte := buffer at: position + 2.
	(byte between: 65 and: 90) ifFalse: [ ^ self ].
	self
		find: (fourBytes bitOr: 16r20202020)
		operation: 11
		with: transforms
		at: position
		after: prefixLength
		upTo: limit
]

{ #category : 'finding' }
BrotliWordFinder >> findAt: position in: aByteArray upTo: limit after: distance betterThan: score [
	"The first word has the distance after `distance`. Places begin at 0. Tell if there is a word."

	| byte |
	buffer := aByteArray.
	base := distance + 1.
	bestScore := score.
	bestLength := 0.
	limit < 4 ifTrue: [ ^ false ].
	byte := buffer at: position + 1.
	self
		findAll: plain
		at: position
		after: 0
		upTo: limit.
	(byte = 32 and: [ limit > 4 ]) ifTrue: [
			self
				findAll: spaced
				at: position + 1
				after: 1
				upTo: limit - 1 ].
	^ bestLength > 0
]

{ #category : 'initialization' }
BrotliWordFinder >> indexWords [
	"First count the words of each hash, and then put each word in its place."

	| count |
	starts := WordArray new: 32769.
	count := 0.
	self wordsDo: [ :slot :entry |
			starts at: slot + 2 put: (starts at: slot + 2) + 1.
			count := count + 1 ].
	2 to: starts size do: [ :index | starts at: index put: (starts at: index) + (starts at: index - 1) ].
	entries := WordArray new: count.
	count := starts copy.
	self wordsDo: [ :slot :entry |
			count at: slot + 1 put: (count at: slot + 1) + 1.
			entries at: (count at: slot + 1) put: entry ]
]

{ #category : 'private' }
BrotliWordFinder >> isSuffix: suffix at: position [

	2 to: suffix size do: [ :index | (suffix at: index) = (buffer at: position + index) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'private' }
BrotliWordFinder >> sameAt: start and: position operation: operation upTo: limit [
	"How many bytes of the word are in the data. `start` begins at 1, `position` at 0."

	| count byte |
	count := 0.
	[
		count < limit and: [
				byte := bytes at: start + count.
				((operation = 11 or: [ operation = 10 and: [ count = 0 ] ]) and: [ byte between: 97 and: 122 ]) ifTrue: [ byte := byte - 32 ].
				byte = (buffer at: position + count + 1) and: [ operation = 0 or: [ byte < 128 ] ] ] ] whileTrue: [ count := count + 1 ].
	^ count
]

{ #category : 'initialization' }
BrotliWordFinder >> setTablesOf: aFinder [

	| tables |
	tables := aFinder tables.
	words := tables first.
	bytes := tables second.
	starts := tables third.
	entries := tables fourth.
	plain := tables fifth.
	spaced := tables sixth
]

{ #category : 'initialization' }
BrotliWordFinder >> setVocabulary: aVocabulary [

	words := aVocabulary words.
	bytes := words bytes.
	self indexWords.
	plain := self transformsOf: aVocabulary after: #[  ].
	spaced := self transformsOf: aVocabulary after: #[ 32 ]
]

{ #category : 'private' }
BrotliWordFinder >> slotFor: fourBytes [

	^ (fourBytes * 16r9E3779B bitShift: -15) bitAnd: 32767
]

{ #category : 'initialization' }
BrotliWordFinder >> tables [

	^ {
		  words.
		  bytes.
		  starts.
		  entries.
		  plain.
		  spaced }
]

{ #category : 'initialization' }
BrotliWordFinder >> transformsOf: aVocabulary after: prefix [

	| lists |
	lists := (1 to: 23) collect: [ :each | Array new: 257 ].
	aVocabulary transforms withIndexDo: [ :transform :index |
			transform prefix = prefix ifTrue: [
					| list slot |
					list := lists at: transform operation + 1.
					transform suffix isEmpty
						ifTrue: [
								list at: 257 put: {
										#[  ].
										(index - 1) } ]
						ifFalse: [
								slot := transform suffix first + 1.
								list at: slot put: ((list at: slot) ifNil: [ #(  ) ]) , { {
										transform suffix.
										(index - 1) } } ] ] ].
	^ lists
]

{ #category : 'private' }
BrotliWordFinder >> try: entry number: number length: length [
	"The score is the one of BrotliChainMatcher."

	| wordLength distance score |
	wordLength := entry bitAnd: 31.
	distance := base + (entry bitShift: -5) + (number bitShift: (words widthOfLength: wordLength)).
	score := length * 135 + 1920 - (30 * (distance highBit - 1)).
	score > bestScore ifFalse: [ ^ self ].
	bestScore := score.
	bestLength := length.
	bestWordLength := wordLength.
	bestDistance := distance
]

{ #category : 'private' }
BrotliWordFinder >> tryWord: entry cutTo: same at: position upTo: limit [
	"Leave out the last bytes, at most 9 of them. After all but one, 'ing ' can be the suffix."

	| length ending |
	length := entry bitAnd: 31.
	length - same > 9 ifTrue: [ ^ self ].
	((plain at: length - same + 1) at: 257) ifNotNil: [ :transform | self try: entry number: transform second length: same ].
	length - same = 1 ifFalse: [ ^ self ].
	ending := (plain at: 2) at: 106.
	(ending isNotNil and: [
		 same + 4 <= limit and: [ (buffer at: position + same + 1) = 105 and: [ self isSuffix: ending first first at: position + same ] ] ])
		ifTrue: [ self try: entry number: ending first second length: same + 4 ]
]

{ #category : 'private' }
BrotliWordFinder >> tryWord: entry with: list at: position after: prefixLength upTo: limit [
	"The whole word is there. A suffix makes it longer."

	| length |
	list ifNil: [ ^ self ].
	length := entry bitAnd: 31.
	(list at: 257) ifNotNil: [ :transform | self try: entry number: transform second length: prefixLength + length ].
	length < limit ifFalse: [ ^ self ].
	(list at: (buffer at: position + length + 1) + 1) ifNotNil: [ :transforms |
			transforms do: [ :transform |
					| suffix |
					suffix := transform first.
					(length + suffix size <= limit and: [ self isSuffix: suffix at: position + length ]) ifTrue: [
						self try: entry number: transform second length: prefixLength + length + suffix size ] ] ]
]

{ #category : 'initialization' }
BrotliWordFinder >> wordsDo: aBlock [
	"Evaluate the block with the slot and the entry for each word."

	4 to: 24 do: [ :length |
			0 to: (words countOfLength: length) - 1 do: [ :number |
				aBlock value: (self slotFor: (bytes uint32AtOffset: (words startOf: number length: length) - 1)) value: number * 32 + length ] ]
]
