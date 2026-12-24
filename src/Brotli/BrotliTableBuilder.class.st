"
I make the table that a reader uses to decode one prefix code.

I get the symbols in the order of their codes, shortest first, and how many codes there are of each length. This is enough, because Brotli gives out the codes in that order (RFC 7932, section 3.2).

	BrotliTableBuilder tableOf: #( 7 1 9 ) counts: #( 1 2 0 0 0 0 0 0 0 0 0 0 0 0 0 )

The table is an Array. The reader takes the next 9 bits as an index, and finds an integer:

- Zero or more: `symbol * 16 + length`. The code has this symbol, and uses `length` bits.
- Negative: the code is longer than 9 bits. The opposite is `start * 16 + bits`. The next `bits` bits after the first nine are an index into the part of the table that begins at `start`.

A code with one symbol uses no bits at all.
"
Class {
	#name : 'BrotliTableBuilder',
	#superclass : 'Object',
	#instVars : [
		'symbols',
		'counts',
		'table',
		'key',
		'next',
		'free'
	],
	#category : 'Brotli-Reading',
	#package : 'Brotli',
	#tag : 'Reading'
}

{ #category : 'instance creation' }
BrotliTableBuilder class >> tableOf: symbols counts: counts [
	"Answer the table for a code. `symbols` are in the order of their codes. `counts` has the number of codes of each length, from 1 to 15."

	^ self new
		  symbols: symbols counts: counts;
		  build
]

{ #category : 'instance creation' }
BrotliTableBuilder class >> tableOfLengths: lengths [
	"Answer the table for a code. `lengths` has the length of each symbol's code, from symbol 0 on. Zero means that the symbol has no code."

	| counts places next symbols |
	counts := Array new: 15 withAll: 0.
	lengths do: [ :each | each = 0 ifFalse: [ counts at: each put: (counts at: each) + 1 ] ].
	places := Array new: 15.
	next := 1.
	1 to: 15 do: [ :length |
			places at: length put: next.
			next := next + (counts at: length) ].
	symbols := Array new: next - 1.
	1 to: lengths size do: [ :index |
			| length |
			(length := lengths at: index) = 0 ifFalse: [
					symbols at: (places at: length) put: index - 1.
					places at: length put: (places at: length) + 1 ] ].
	^ self tableOf: symbols counts: counts
]

{ #category : 'building' }
BrotliTableBuilder >> addLongCodes [
	"Codes that begin with the same nine bits share one part of the table."

	| prefix start size |
	prefix := -1.
	start := free.
	size := 0.
	10 to: 15 do: [ :length |
			(counts at: length) to: 1 by: -1 do: [ :left |
					(key bitAnd: 511) = prefix ifFalse: [
							prefix := key bitAnd: 511.
							start := free.
							size := self addPartFor: prefix length: length left: left ].
					next := next + 1.
					start + (key bitShift: -9) to: start + size - 1 by: (1 bitShift: length - 9) do: [ :place |
					table at: place put: (symbols at: next) * 16 + length ].
					self advanceKey: (1 bitShift: length - 1) ] ]
]

{ #category : 'building' }
BrotliTableBuilder >> addPartFor: prefix length: shortest left: left [
	"Add a part to the table for the codes that begin with `prefix`. Of these, the next one has the length `shortest`, and `left` codes of this length are left. Answer the size of the part."

	| length places size |
	length := shortest.
	places := (1 bitShift: length - 9) - left.
	[ places > 0 and: [ length < 15 ] ] whileTrue: [
			length := length + 1.
			places := places * 2 - (counts at: length) ].
	size := 1 bitShift: length - 9.
	[ free + size - 1 > table size ] whileTrue: [ table := table , (Array new: table size) ].
	table at: prefix + 1 put: (free * 16 + length - 9) negated.
	free := free + size.
	^ size
]

{ #category : 'building' }
BrotliTableBuilder >> addShortCodesOf: length [
	"The table for codes of this length is twice the table for the shorter ones, and the codes of this length go into the places that are still wrong."

	| half |
	half := 1 bitShift: length - 1.
	table
		replaceFrom: half + 1
		to: half * 2
		with: table
		startingAt: 1.
	(counts at: length) timesRepeat: [
			next := next + 1.
			table at: key + 1 put: (symbols at: next) * 16 + length.
			self advanceKey: half ]
]

{ #category : 'building' }
BrotliTableBuilder >> advanceKey: highestBit [
	"Codes are read from their highest bit, so the key is the code with its bits reversed. Add one to the code."

	| bit |
	bit := highestBit.
	[ (key bitAnd: bit) = 0 ] whileFalse: [
			key := key - bit.
			bit := bit bitShift: -1.
			bit = 0 ifTrue: [ ^ self ] ].
	key := key + bit
]

{ #category : 'building' }
BrotliTableBuilder >> build [

	symbols size = 1 ifTrue: [ ^ Array new: 512 withAll: symbols first * 16 ].
	table := Array new: 512.
	key := 0.
	next := 0.
	1 to: 9 do: [ :length | self addShortCodesOf: length ].
	free := 513.
	next < symbols size ifTrue: [ self addLongCodes ].
	^ table
]

{ #category : 'initialization' }
BrotliTableBuilder >> symbols: aCollection counts: anArray [

	symbols := aCollection.
	counts := anArray
]
