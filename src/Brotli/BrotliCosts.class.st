"
I tell how many bits a command, a distance and a literal will need, before there are prefix codes for them. I guess it from the commands that were found before for the same data. The numbers are in the units of `BrotliHistogram`.

- `commandCosts`: for each insert code and each copy code, the cost of the symbol and of its extra bits, as an item of 24 x 24. After them are the same for commands that use the last distance again.
- `distanceCosts`: for each symbol of a distance, with its extra bits.
- `literalSums`: for each place, the cost of all literals before it.
"
Class {
	#name : 'BrotliCosts',
	#superclass : 'Object',
	#instVars : [
		'commandCosts',
		'distanceCosts',
		'literalSums'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliCosts >> commandCosts [

	^ commandCosts
]

{ #category : 'private' }
BrotliCosts >> costsOf: histogram [
	"A symbol that is not there would cost two bits more than one that is there once."

	| all |
	all := self widthOf: (histogram total max: 1).
	^ histogram counts collect: [ :count |
			  count = 0
				  ifTrue: [ all + (2 * BrotliHistogram unit) ]
				  ifFalse: [ all - (self widthOf: count) max: BrotliHistogram unit // 2 ] ]
]

{ #category : 'accessing' }
BrotliCosts >> distanceCosts [

	^ distanceCosts
]

{ #category : 'initialization' }
BrotliCosts >> guessFor: buffer from: start to: end [
	"Nothing is known about the commands: a higher symbol is a bit rarer. A byte is as frequent in the literals as in the data."

	| histogram |
	self
		setCommandCosts: ((0 to: 703) collect: [ :symbol | self widthOf: 11 + symbol ])
		distanceCosts: ((0 to: 139) collect: [ :symbol | self widthOf: 20 + symbol ]).
	histogram := BrotliHistogram ofSize: 256.
	histogram addAll: buffer from: start + 1 to: end.
	self
		sumLiterals: buffer
		from: start
		to: end
		with: (self costsOf: histogram)
]

{ #category : 'initialization' }
BrotliCosts >> learnFrom: commands in: buffer from: start to: end [

	| literals symbols distances position |
	literals := BrotliHistogram ofSize: 256.
	symbols := BrotliHistogram ofSize: 704.
	distances := BrotliHistogram ofSize: 140.
	position := start.
	1 to: commands size do: [ :index |
			symbols add: (commands symbolAt: index).
			(commands distanceSymbolAt: index) ifNotNil: [ :symbol | distances add: symbol ].
			literals addAll: buffer from: position + 1 to: position + (commands insertLengths at: index).
			position := position + (commands insertLengths at: index) + (commands advances at: index) ].
	self setCommandCosts: (self costsOf: symbols) distanceCosts: (self costsOf: distances).
	self
		sumLiterals: buffer
		from: start
		to: end
		with: (self costsOf: literals)
]

{ #category : 'accessing' }
BrotliCosts >> literalSums [

	^ literalSums
]

{ #category : 'private' }
BrotliCosts >> setCommandCosts: symbolCosts distanceCosts: aCollection [

	distanceCosts := aCollection asArray.
	17 to: distanceCosts size do: [ :index | distanceCosts at: index put: (distanceCosts at: index) + ((index - 17 // 2 + 1) * 64) ].
	commandCosts := Array new: 24 * 24 * 2.
	0 to: 23 do: [ :insertCode |
			0 to: 23 do: [ :copyCode |
					| symbol cost |
					symbol := BrotliCommands symbolForInsertCode: insertCode copyCode: copyCode isLastDistance: false.
					cost := (symbolCosts at: symbol + 1) + (((InsertWidths at: symbol + 1) + (CopyWidths at: symbol + 1)) * 64).
					commandCosts at: insertCode * 24 + copyCode + 1 put: cost.
					cost := cost + (distanceCosts at: 1).
					symbol := BrotliCommands symbolForInsertCode: insertCode copyCode: copyCode isLastDistance: true.
					symbol < 128 ifTrue: [
						cost := (symbolCosts at: symbol + 1) + (((InsertWidths at: symbol + 1) + (CopyWidths at: symbol + 1)) * 64) ].
					commandCosts at: 576 + (insertCode * 24) + copyCode + 1 put: cost ] ]
]

{ #category : 'private' }
BrotliCosts >> sumLiterals: buffer from: start to: end with: costs [

	| sum |
	literalSums := WordArray new: end - start + 1.
	sum := 0.
	1 to: end - start do: [ :index |
			sum := sum + (costs at: (buffer at: start + index) + 1).
			literalSums at: index + 1 put: sum ]
]

{ #category : 'private' }
BrotliCosts >> widthOf: number [
	"Its logarithm to the base 2."

	^ ((number log: 2) * BrotliHistogram unit) rounded
]
