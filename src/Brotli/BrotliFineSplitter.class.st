"
I choose for each symbol the type of block that is best for it, so that a block can begin and end anywhere. This takes more time than my superclass, and gives smaller results when the data has parts of different sorts.

I begin with the types that my superclass finds, or with samples from everywhere if those are too many or only one. Then I find the cheapest way through all symbols, where to go to another type has its cost too. The symbols that a type got make its new histogram, and I do it again.

- `typeLimit`: how many types I try.
- `widths`: for each symbol and each type, what the symbol costs.
- `changes`: for each place, one bit for each type. It says that it is better to come from the best type than to stay in this one.
- `bestTypes`: for each place, the best type there.
"
Class {
	#name : 'BrotliFineSplitter',
	#superclass : 'BrotliSplitter',
	#instVars : [
		'typeLimit',
		'typeCount',
		'widths',
		'changes',
		'bestTypes'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliFineSplitter >> computeWidths [
	"A symbol that a type does not have costs two bits more than one that it has once. A type that lost all its symbols costs so much that it stays empty."

	widths := Array new: alphabetSize * typeCount.
	histograms withIndexDo: [ :histogram :type |
			| all counts |
			all := (histogram isEmpty
				        ifTrue: [ 1 << 20 ]
				        ifFalse: [ histogram total ]) log: 2.
			counts := histogram counts.
			1 to: alphabetSize do: [ :symbol |
					| count |
					count := counts at: symbol.
					widths at: (symbol - 1) * typeCount + type put: (count = 0
							 ifTrue: [ (all + 2) * 64 ]
							 ifFalse: [ (all - (count log: 2)) * 64 ]) rounded ] ]
]

{ #category : 'private' }
BrotliFineSplitter >> countSymbolsOf: types [

	histograms := (1 to: typeCount) collect: [ :type | BrotliHistogram ofSize: alphabetSize ].
	self runsOf: types do: [ :first :last :type | (histograms at: type + 1) addAll: symbols from: first to: last ]
]

{ #category : 'private' }
BrotliFineSplitter >> findWay [
	"To change the type needs about 30 bits."

	| sums |
	sums := Array new: typeCount withAll: 0.
	changes := Array new: size.
	bestTypes := ByteArray new: size.
	1 to: size do: [ :place |
			| row least best bits |
			row := (symbols at: place) * typeCount.
			least := SmallInteger maxVal.
			1 to: typeCount do: [ :type |
					| sum |
					sum := (sums at: type) + (widths at: row + type).
					sums at: type put: sum.
					sum < least ifTrue: [
							least := sum.
							best := type ] ].
			bits := 0.
			1 to: typeCount do: [ :type |
					| sum |
					sum := (sums at: type) - least.
					sum >= 1920 ifTrue: [
							sum := 1920.
							bits := bits + (1 bitShift: type - 1) ].
					sums at: type put: sum ].
			changes at: place put: bits.
			bestTypes at: place put: best ]
]

{ #category : 'private' }
BrotliFineSplitter >> goBack [
	"Answer the type for each symbol."

	| types type |
	types := ByteArray new: size.
	type := bestTypes at: size.
	types at: size put: type.
	size - 1 to: 1 by: -1 do: [ :place |
			((changes at: place) bitAnd: (1 bitShift: type - 1)) = 0 ifFalse: [ type := bestTypes at: place ].
			types at: place put: type ].
	^ types
]

{ #category : 'initialization' }
BrotliFineSplitter >> initialize [

	super initialize.
	typeLimit := 32.
	pieceSize := 512
]

{ #category : 'private' }
BrotliFineSplitter >> runsOf: types do: aBlock [
	"Evaluate the block with the first and the last place of each run of the same type, and with the type, from 0 on."

	| first |
	first := 1.
	2 to: size do: [ :place |
			(types at: place) = (types at: first) ifFalse: [
					aBlock value: first value: place - 1 value: (types at: first) - 1.
					first := place ] ].
	aBlock value: first value: size value: (types at: first) - 1
]

{ #category : 'accessing' }
BrotliFineSplitter >> splitOf: anArray size: anInteger alphabetSize: another [

	| types rough |
	rough := super splitOf: anArray size: anInteger alphabetSize: another.
	(histograms size between: 2 and: 40) ifFalse: [ self takeSamples ].
	typeCount := histograms size.
	typeCount < 2 ifTrue: [ ^ rough ].
	3 timesRepeat: [
			self computeWidths.
			self findWay.
			types := self goBack.
			self countSymbolsOf: types ].
	split := BrotliBlockSplit new.
	self runsOf: types do: [ :first :last :type | split add: last - first + 1 type: type ].
	^ split withTypes: (BrotliClustering on: histograms) numbers
]

{ #category : 'private' }
BrotliFineSplitter >> takeSamples [

	| step |
	typeCount := size // pieceSize + 1 min: typeLimit.
	step := size // typeCount.
	histograms := (1 to: typeCount) collect: [ :number |
			              | first |
			              first := (number - 1) * step + 1.
			              (BrotliHistogram ofSize: alphabetSize)
				              addAll: symbols from: first to: first + (step min: 1024) - 1;
				              yourself ]
]

{ #category : 'accessing' }
BrotliFineSplitter >> typeLimit: anInteger [

	typeLimit := anInteger
]
