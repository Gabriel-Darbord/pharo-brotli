"
I say how often each symbol is in some data, and how many bits a prefix code needs for it.

	letters := BrotliHistogram ofSize: 256.
	letters addAll: 'aaaabbbb' asByteArray from: 1 to: 8.
	letters width / BrotliHistogram unit. ""8, one bit for each letter, without the description of the code""

I count bits in small parts, so that whole numbers are enough: `unit` of them are one bit.

`gainWith:` tells how many bits less one code for two histograms needs than a code for each. It looks only at the symbols that both have.

- `counts`: the count for each symbol, from symbol 0 on.
- `symbols`: the first `symbolCount` of its items are the symbols whose count is not 0.
- `total`: the sum of all counts.
"
Class {
	#name : 'BrotliHistogram',
	#superclass : 'Object',
	#instVars : [
		'counts',
		'symbols',
		'total',
		'symbolCount'
	],
	#classVars : [
		'Entropies'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliHistogram class >> descriptionWidth [
	"About how many units each symbol needs in the description of a code."

	^ 200
]

{ #category : 'class initialization' }
BrotliHistogram class >> initialize [
	"For each count, the count times its logarithm to the base 2, in units."

	Entropies := (0 to: 4096) collect: [ :count |
			             count < 2
				             ifTrue: [ 0 ]
				             ifFalse: [ (count * (count log: 2) * self unit) rounded ] ]
]

{ #category : 'instance creation' }
BrotliHistogram class >> ofSize: anInteger [

	^ self new setSize: anInteger
]

{ #category : 'accessing' }
BrotliHistogram class >> unit [
	"How many parts one bit has."

	^ 64
]

{ #category : 'adding' }
BrotliHistogram >> add: symbol [

	self add: 1 of: symbol.
	total := total + 1
]

{ #category : 'private' }
BrotliHistogram >> add: number of: symbol [

	| count |
	count := counts at: symbol + 1.
	count = 0 ifTrue: [
			symbolCount := symbolCount + 1.
			symbols at: symbolCount put: symbol ].
	counts at: symbol + 1 put: count + number
]

{ #category : 'adding' }
BrotliHistogram >> addAll: anArray from: first to: last [

	first to: last do: [ :index |
			| symbol count |
			symbol := anArray at: index.
			count := counts at: symbol + 1.
			count = 0
				ifTrue: [ self add: 1 of: symbol ]
				ifFalse: [ counts at: symbol + 1 put: count + 1 ] ].
	total := total + (last - first + 1 max: 0)
]

{ #category : 'adding' }
BrotliHistogram >> addHistogram: aHistogram [

	| others otherSymbols |
	others := aHistogram counts.
	otherSymbols := aHistogram symbols.
	1 to: aHistogram symbolCount do: [ :index |
			| symbol |
			symbol := otherSymbols at: index.
			self add: (others at: symbol + 1) of: symbol ].
	total := total + aHistogram total
]

{ #category : 'accessing' }
BrotliHistogram >> counts [

	^ counts
]

{ #category : 'private' }
BrotliHistogram >> entropyOf: count [
	"The count times its logarithm, in units. Between two items of the table, the value is on a straight line."

	| shift index low |
	count < 4096 ifTrue: [ ^ Entropies at: count + 1 ].
	shift := count highBit - 12.
	index := (count bitShift: 0 - shift) + 1.
	low := Entropies at: index.
	^ (low bitShift: shift) + ((count bitAnd: (1 bitShift: shift) - 1) * ((Entropies at: index + 1) - low)) + (count * shift * 64)
]

{ #category : 'accessing' }
BrotliHistogram >> gainWith: aHistogram [
	"The units that one code for both saves. Negative if two codes are better."

	| gain others smaller size |
	size := aHistogram total.
	(size = 0 or: [ total = 0 ]) ifTrue: [ ^ 0 ].
	gain := (self entropyOf: total) + (self entropyOf: size) - (self entropyOf: total + size) + 640.
	others := aHistogram counts.
	smaller := symbolCount < aHistogram symbolCount
		           ifTrue: [ symbols ]
		           ifFalse: [ aHistogram symbols ].
	1 to: (symbolCount min: aHistogram symbolCount) do: [ :index |
			| symbol one other both |
			symbol := smaller at: index.
			one := counts at: symbol + 1.
			other := others at: symbol + 1.
			(one = 0 or: [ other = 0 ]) ifFalse: [
					both := one + other.
					gain := both < 4096
						        ifTrue: [ gain + (Entropies at: both + 1) - (Entropies at: one + 1) - (Entropies at: other + 1) + 200 ]
						        ifFalse: [ gain + (self entropyOf: both) - (self entropyOf: one) - (self entropyOf: other) + 200 ] ] ].
	^ gain
]

{ #category : 'testing' }
BrotliHistogram >> isEmpty [

	^ total = 0
]

{ #category : 'initialization' }
BrotliHistogram >> setSize: anInteger [

	counts := Array new: anInteger withAll: 0.
	symbols := Array new: anInteger.
	symbolCount := total := 0
]

{ #category : 'accessing' }
BrotliHistogram >> symbolCount [
	"How many symbols there are."

	^ symbolCount
]

{ #category : 'accessing' }
BrotliHistogram >> symbols [
	"Only the first ones are there, see `symbolCount`."

	^ symbols
]

{ #category : 'accessing' }
BrotliHistogram >> total [

	^ total
]

{ #category : 'accessing' }
BrotliHistogram >> width [
	"The units for the data with the best code. The description of the code is not in it."

	| sum |
	sum := self entropyOf: total.
	1 to: symbolCount do: [ :index | sum := sum - (self entropyOf: (counts at: (symbols at: index) + 1)) ].
	^ sum
]
