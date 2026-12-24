"
I am a prefix code that is made for some data: a frequent symbol gets few bits, and a rare one gets many.

	code := BrotliPrefixCode ofCounts: #( 10 0 1 3 ).
	code lengths. ""#[ 1 0 2 2 ]""

`counts` says how often each symbol is there, from symbol 0 on. `lengths` has the number of bits for each symbol. `codes` has `code * 16 + length`, with the bits of the code already in the order in which they are written.

I also write my description before the data, so that a reader can make the same code (RFC 7932, section 3.4 and 3.5).
"
Class {
	#name : 'BrotliPrefixCode',
	#superclass : 'Object',
	#instVars : [
		'counts',
		'lengths',
		'codes',
		'symbols'
	],
	#classVars : [
		'LengthOrder',
		'LengthsOfLengths'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'class initialization' }
BrotliPrefixCode class >> initialize [
	"The lengths of the code for lengths are written with a fixed code: here `code * 16 + length` for the lengths 0 to 5, in this order (RFC 7932, section 3.5)."

	LengthsOfLengths := #( 2 116 51 34 18 244 ).
	LengthOrder := #( 1 2 3 4 0 5 17 6 16 7 8 9 10 11 12 13 14 15 )
]

{ #category : 'instance creation' }
BrotliPrefixCode class >> ofCounts: aCollection [

	^ self ofCounts: aCollection longest: 15
]

{ #category : 'instance creation' }
BrotliPrefixCode class >> ofCounts: aCollection longest: anInteger [
	"Answer the best code whose lengths are at most `anInteger`, or almost the best one."

	^ self new setCounts: aCollection longest: anInteger
]

{ #category : 'private' }
BrotliPrefixCode >> addTokens: length count: count repeat: repeat to: tokens [
	"Repeats that follow each other are the digits of one number, the highest first. Each has two bits for token 16, and three for token 17."

	| width left digits |
	left := count.
	width := repeat - 14.
	"With one length by itself, one digit is enough."
	left = (3 + (1 bitShift: width)) ifTrue: [
			tokens add: length.
			left := left - 1 ].
	left < 3 ifTrue: [ ^ left timesRepeat: [ tokens add: length ] ].
	digits := OrderedCollection new.
	left := left - 3.
	[ left >= 0 ] whileTrue: [
			digits addFirst: (left bitAnd: (1 bitShift: width) - 1) * 32 + repeat.
			left := (left bitShift: 0 - width) - 1 ].
	tokens addAll: digits
]

{ #category : 'accessing' }
BrotliPrefixCode >> codes [

	^ codes
]

{ #category : 'initialization' }
BrotliPrefixCode >> computeCodes [
	"Codes of one length are numbers that follow each other, in the order of the symbols (RFC 7932, section 3.2)."

	| countOfLength next code |
	countOfLength := Array new: 16 withAll: 0.
	symbols do: [ :symbol |
			| length |
			length := lengths at: symbol + 1.
			countOfLength at: length + 1 put: (countOfLength at: length + 1) + 1 ].
	countOfLength at: 1 put: 0.
	next := Array new: 16.
	code := 0.
	1 to: 15 do: [ :length |
			code := code + (countOfLength at: length) * 2.
			next at: length + 1 put: code ].
	symbols do: [ :symbol |
			| length |
			length := lengths at: symbol + 1.
			length > 0 ifTrue: [
					code := next at: length + 1.
					next at: length + 1 put: code + 1.
					codes at: symbol + 1 put: ((self reverse: code width: length) bitShift: 4) + length ] ]
]

{ #category : 'initialization' }
BrotliPrefixCode >> computeLengths: longest [
	"Join the two rarest nodes again and again (Huffman). If a code is then too long, treat rare symbols as if they were more frequent, and try again."

	| leaves least |
	leaves := OrderedCollection new.
	counts withIndexDo: [ :count :index | count > 0 ifTrue: [ leaves add: (count bitShift: 12) + index ] ].
	symbols := leaves collect: [ :each | (each bitAnd: 4095) - 1 ] as: Array.
	leaves size < 2 ifTrue: [ ^ self ].
	leaves := leaves asArray sort.
	least := 1.
	[ self try: leaves least: least longest: longest ] whileFalse: [ least := least * 2 ]
]

{ #category : 'accessing' }
BrotliPrefixCode >> dataWidth [
	"The number of bits for all the data that I was made for."

	^ symbols inject: 0 into: [ :sum :symbol | sum + ((counts at: symbol + 1) * (lengths at: symbol + 1)) ]
]

{ #category : 'accessing' }
BrotliPrefixCode >> lengths [

	^ lengths
]

{ #category : 'private' }
BrotliPrefixCode >> reverse: code width: width [
	"A code is written from its highest bit, but the writer begins with the lowest one."

	| left result |
	left := code.
	result := 0.
	width timesRepeat: [
			result := result * 2 + (left bitAnd: 1).
			left := left bitShift: -1 ].
	^ result
]

{ #category : 'initialization' }
BrotliPrefixCode >> setCounts: aCollection longest: longest [

	counts := aCollection.
	lengths := ByteArray new: counts size.
	codes := Array new: counts size withAll: 0.
	self computeLengths: longest.
	self computeCodes
]

{ #category : 'private' }
BrotliPrefixCode >> tokens [
	"My lengths up to the last one that is not 0. Token 16 repeats the length before it, and 17 repeats zero. A token with a number for the repeat is `number * 32 + token`."

	| tokens previous last index |
	tokens := OrderedCollection new.
	previous := 8.
	last := symbols last + 1.
	index := 1.
	[ index <= last ] whileTrue: [
			| length next |
			length := lengths at: index.
			next := index + 1.
			[ next <= last and: [ (lengths at: next) = length ] ] whileTrue: [ next := next + 1 ].
			length = 0
				ifTrue: [
						self
							addTokens: 0
							count: next - index
							repeat: 17
							to: tokens ]
				ifFalse: [
						| count |
						count := next - index.
						length = previous ifFalse: [
								tokens add: length.
								count := count - 1 ].
						self
							addTokens: length
							count: count
							repeat: 16
							to: tokens.
						previous := length ].
			index := next ].
	^ tokens
]

{ #category : 'initialization' }
BrotliPrefixCode >> try: leaves least: least longest: longest [
	"Two lists are enough, because both are in increasing order: the leaves, and the nodes made of two others. Tell if no code is too long."

	| size weights parents leaf node depths |
	size := leaves size.
	weights := Array new: size * 2.
	parents := Array new: size * 2.
	1 to: size do: [ :index | weights at: index put: (((leaves at: index) bitShift: -12) max: least) ].
	leaf := 1.
	node := size + 1.
	size + 1 to: size * 2 - 1 do: [ :next |
			| weight |
			weight := 0.
			2 timesRepeat: [
					| child |
					(node = next or: [ leaf <= size and: [ (weights at: leaf) <= (weights at: node) ] ])
						ifTrue: [
								child := leaf.
								leaf := leaf + 1 ]
						ifFalse: [
								child := node.
								node := node + 1 ].
					parents at: child put: next.
					weight := weight + (weights at: child) ].
			weights at: next put: weight ].
	depths := parents.
	depths at: size * 2 - 1 put: 0.
	size * 2 - 2 to: 1 by: -1 do: [ :index | depths at: index put: (depths at: (parents at: index)) + 1 ].
	(depths at: 1) > longest ifTrue: [ ^ false ].
	1 to: size do: [ :index | lengths at: ((leaves at: index) bitAnd: 4095) put: (depths at: index) ].
	^ true
]

{ #category : 'writing' }
BrotliPrefixCode >> write: symbol on: aBitWriter [

	| code |
	code := codes at: symbol + 1.
	aBitWriter write: (code bitShift: -4) width: (code bitAnd: 15)
]

{ #category : 'private' }
BrotliPrefixCode >> writeLength: length on: aBitWriter [

	| code |
	code := LengthsOfLengths at: length + 1.
	aBitWriter write: (code bitShift: -4) width: (code bitAnd: 15)
]

{ #category : 'private' }
BrotliPrefixCode >> writeLengthsOf: aPrefixCode on: aBitWriter [
	"Leave out zeros at the beginning and at the end."

	| all last skipped |
	all := LengthOrder collect: [ :token | aPrefixCode lengths at: token + 1 ].
	last := all findLast: [ :length | length > 0 ].
	skipped := (all at: 1) + (all at: 2) > 0
		           ifTrue: [ 0 ]
		           ifFalse: [
				           (all at: 3) = 0
					           ifTrue: [ 3 ]
					           ifFalse: [ 2 ] ].
	aBitWriter write: skipped width: 2.
	skipped + 1 to: last do: [ :index | self writeLength: (all at: index) on: aBitWriter ]
]

{ #category : 'writing' }
BrotliPrefixCode >> writeLengthsOn: aBitWriter [
	"The lengths have a small prefix code of their own (RFC 7932, section 3.5)."

	| tokens tokenCounts code isSingle |
	tokens := self tokens.
	tokenCounts := Array new: 18 withAll: 0.
	tokens do: [ :token |
			| symbol |
			symbol := token bitAnd: 31.
			tokenCounts at: symbol + 1 put: (tokenCounts at: symbol + 1) + 1 ].
	code := BrotliPrefixCode ofCounts: tokenCounts longest: 5.
	isSingle := (tokenCounts occurrencesOf: 0) = 17.
	isSingle
		ifTrue: [ self writeSingleLengthOf: tokenCounts on: aBitWriter ]
		ifFalse: [ self writeLengthsOf: code on: aBitWriter ].
	tokens do: [ :token |
			| symbol |
			symbol := token bitAnd: 31.
			code write: symbol on: aBitWriter.
			symbol > 15 ifTrue: [ aBitWriter write: (token bitShift: -5) width: symbol - 14 ] ]
]

{ #category : 'writing' }
BrotliPrefixCode >> writeOn: aBitWriter [
	"Write what a reader needs to make this code."

	self writeOn: aBitWriter alphabetSize: counts size
]

{ #category : 'writing' }
BrotliPrefixCode >> writeOn: aBitWriter alphabetSize: alphabetSize [

	symbols size <= 4
		ifTrue: [ self writeSymbolsOn: aBitWriter alphabetSize: alphabetSize ]
		ifFalse: [ self writeLengthsOn: aBitWriter ]
]

{ #category : 'private' }
BrotliPrefixCode >> writeSingleLengthOf: tokenCounts on: aBitWriter [
	"All tokens are the same. Its code has no bits, and any length says that it is there."

	aBitWriter write: 0 width: 2.
	LengthOrder do: [ :token |
			self
				writeLength: ((tokenCounts at: token + 1) > 0
						 ifTrue: [ 3 ]
						 ifFalse: [ 0 ])
				on: aBitWriter ]
]

{ #category : 'writing' }
BrotliPrefixCode >> writeSymbolsOn: aBitWriter alphabetSize: alphabetSize [
	"One to four symbols, the shortest code first (RFC 7932, section 3.4)."

	| sorted width |
	sorted := symbols isEmpty
		          ifTrue: [ #( 0 ) ]
		          ifFalse: [ symbols sorted: [ :a :b | (lengths at: a + 1) <= (lengths at: b + 1) ] ].
	width := (alphabetSize - 1) highBit.
	aBitWriter
		write: 1 width: 2;
		write: sorted size - 1 width: 2.
	sorted do: [ :symbol | aBitWriter write: symbol width: width ].
	sorted size = 4 ifTrue: [
			aBitWriter
				write: ((lengths at: sorted first + 1) = 1
						 ifTrue: [ 1 ]
						 ifFalse: [ 0 ])
				width: 1 ]
]
