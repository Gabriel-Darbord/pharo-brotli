"
I am all symbols of one kind in a meta-block: the literals, the commands or the distances. I choose their blocks and their prefix codes, and write them.

- `symbols`, `size`: the symbols in the order in which they are written.
- `contexts`: for each symbol, a number that is known before it, such as the kind of the last letter. It chooses the code, together with the type of the block. Nil if there is one context only.
- `split`: the blocks.
- `numbers`: for each context of each type of blocks, the number of its code, from 1 on.
- `codes`: the prefix codes.
- `clustering`: which contexts share a code. I keep it, because the question how wide my data gets (`width`) comes before the choice.

I am used in this order: `splitWith:` if there can be more than one block, `makeCodes`, then the parts of the header, `begin`, and `writeNext` for each symbol.
"
Class {
	#name : 'BrotliSymbols',
	#superclass : 'Object',
	#instVars : [
		'symbols',
		'size',
		'alphabetSize',
		'contexts',
		'contextCount',
		'split',
		'numbers',
		'codes',
		'typeCode',
		'lengthCode',
		'output',
		'index',
		'left',
		'block',
		'type',
		'typeBefore',
		'codesOfType',
		'codesOfBlock',
		'clustering'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
BrotliSymbols class >> on: anArray size: anInteger alphabetSize: another [

	^ self new setSymbols: anArray size: anInteger alphabetSize: another
]

{ #category : 'writing' }
BrotliSymbols >> begin [

	type := 0.
	typeBefore := 1.
	index := 0.
	block := 1.
	codesOfType := (0 to: split typeCount - 1) collect: [ :each |
		               (1 to: contextCount) collect: [ :context | (codes at: (numbers at: each * contextCount + context)) codes ] ].
	self beginBlock
]

{ #category : 'private' }
BrotliSymbols >> beginBlock [

	left := split lengths at: block.
	codesOfBlock := codesOfType at: (split types at: block) + 1
]

{ #category : 'private' }
BrotliSymbols >> clusteringOfContexts [
	"First join the contexts of each type, and then those of all types."

	| histograms groups groupNumbers all |
	clustering ifNotNil: [ ^ clustering ].
	histograms := self histogramsOfContexts.
	split typeCount = 1 ifTrue: [ ^ clustering := BrotliClustering on: histograms ].
	groups := OrderedCollection new.
	groupNumbers := OrderedCollection new.
	0 to: split typeCount - 1 do: [ :each |
			| joined |
			joined := BrotliClustering on: (histograms copyFrom: each * contextCount + 1 to: (each + 1) * contextCount).
			groupNumbers addAll: (joined numbers collect: [ :number | number + groups size ]).
			groups addAll: joined groups ].
	all := BrotliClustering on: groups.
	^ clustering := all numbers: (groupNumbers collect: [ :number | all numbers at: number ])
]

{ #category : 'accessing' }
BrotliSymbols >> codes [

	^ codes
]

{ #category : 'accessing' }
BrotliSymbols >> contexts: aByteArray count: anInteger [

	contexts := aByteArray.
	contextCount := anInteger.
	clustering := nil
]

{ #category : 'private' }
BrotliSymbols >> histogramsOfContexts [

	| histograms first |
	histograms := Array new: split typeCount * contextCount.
	first := 1.
	split types with: split lengths do: [ :each :length |
			| offset |
			offset := each * contextCount + 1.
			first to: first + length - 1 do: [ :place |
					| number histogram |
					number := (contexts at: place) + offset.
					histogram := histograms at: number.
					histogram ifNil: [ histogram := histograms at: number put: (BrotliHistogram ofSize: alphabetSize) ].
					histogram add: (symbols at: place) ].
			first := first + length ].
	^ histograms
]

{ #category : 'private' }
BrotliSymbols >> histogramsOfTypes [

	| histograms first |
	histograms := (1 to: split typeCount) collect: [ :each | BrotliHistogram ofSize: alphabetSize ].
	first := 1.
	split types with: split lengths do: [ :each :length |
			(histograms at: each + 1) addAll: symbols from: first to: first + length - 1.
			first := first + length ].
	^ histograms
]

{ #category : 'preparing' }
BrotliSymbols >> makeCodes [

	| groups |
	contexts
		ifNil: [
				numbers := (1 to: split typeCount) asArray.
				groups := self histogramsOfTypes ]
		ifNotNil: [
				numbers := self clusteringOfContexts numbers.
				groups := self clusteringOfContexts groups ].
	codes := groups collect: [ :each | BrotliPrefixCode ofCounts: each counts ] as: Array
]

{ #category : 'private' }
BrotliSymbols >> nextBlock [

	block := block + 1.
	typeCode write: (self symbolForType: (split types at: block)) on: output.
	self writeLength: (split lengths at: block).
	self beginBlock
]

{ #category : 'initialization' }
BrotliSymbols >> setSymbols: anArray size: anInteger alphabetSize: another [

	symbols := anArray.
	size := anInteger.
	alphabetSize := another.
	contextCount := 1.
	split := BrotliBlockSplit new.
	split add: size type: 0
]

{ #category : 'preparing' }
BrotliSymbols >> splitWith: aSplitter [

	split := aSplitter splitOf: symbols size: size alphabetSize: alphabetSize.
	clustering := nil
]

{ #category : 'private' }
BrotliSymbols >> symbolForLength: length [

	^ (BlockBases findLast: [ :base | base <= length ]) - 1
]

{ #category : 'private' }
BrotliSymbols >> symbolForType: next [
	"The type before the last one is 0, the number after the last one is 1."

	| symbol |
	symbol := next = typeBefore
		          ifTrue: [ 0 ]
		          ifFalse: [
				          next = (type + 1)
					          ifTrue: [ 1 ]
					          ifFalse: [ next + 2 ] ].
	typeBefore := type.
	type := next.
	^ symbol
]

{ #category : 'accessing' }
BrotliSymbols >> typeCount [

	^ split typeCount
]

{ #category : 'accessing' }
BrotliSymbols >> width [
	"About how many units my symbols, codes and blocks need. A place in the context map that has another code than the one before it needs about 7 bits."

	| sum |
	sum := split types size * 1920.
	self clusteringOfContexts numbers overlappingPairsDo: [ :one :other | one = other ifFalse: [ sum := sum + 450 ] ].
	^ self clusteringOfContexts groups inject: sum into: [ :all :each | all + each width + (each symbolCount * 200) + 640 ]
]

{ #category : 'accessing' }
BrotliSymbols >> widthOfContexts [
	"About how many units my symbols need with a code for each context."

	^ self histogramsOfContexts
		  inject: 0
		  into: [ :sum :each | each ifNil: [ sum ] ifNotNil: [ sum + each width + (each symbolCount * 200) ] ]
]

{ #category : 'writing the header' }
BrotliSymbols >> writeBlocksOn: aBitWriter [
	"The number of types, and the codes for the blocks (RFC 7932, section 6)."

	| typeCounts lengthCounts |
	output := aBitWriter.
	output writeCount: split typeCount.
	split typeCount = 1 ifTrue: [ ^ self ].
	typeCounts := Array new: split typeCount + 2 withAll: 0.
	type := 0.
	typeBefore := 1.
	split types allButFirstDo: [ :each |
			| symbol |
			symbol := self symbolForType: each.
			typeCounts at: symbol + 1 put: (typeCounts at: symbol + 1) + 1 ].
	lengthCounts := Array new: 26 withAll: 0.
	split lengths do: [ :each |
			| symbol |
			symbol := self symbolForLength: each.
			lengthCounts at: symbol + 1 put: (lengthCounts at: symbol + 1) + 1 ].
	typeCode := BrotliPrefixCode ofCounts: typeCounts.
	lengthCode := BrotliPrefixCode ofCounts: lengthCounts.
	typeCode writeOn: output.
	lengthCode writeOn: output.
	self writeLength: split lengths first
]

{ #category : 'writing the header' }
BrotliSymbols >> writeCodes [

	codes do: [ :each | each writeOn: output alphabetSize: alphabetSize ]
]

{ #category : 'writing the header' }
BrotliSymbols >> writeContextMap [
	"Which code each context has (RFC 7932, section 7.3)."

	output writeCount: codes size.
	codes size > 1 ifTrue: [
		(BrotliContextMapWriter on: output) write: (numbers collect: [ :each | each - 1 ] as: Array) codeCount: codes size ]
]

{ #category : 'private' }
BrotliSymbols >> writeInContext: count [

	| bits width |
	bits := width := 0.
	index + 1 to: index + count do: [ :place |
			| code |
			code := (codesOfBlock at: (contexts at: place) + 1) at: (symbols at: place) + 1.
			bits := bits + ((code bitShift: -4) bitShift: width).
			width := width + (code bitAnd: 15).
			width > 17 ifTrue: [
					output write: bits width: width.
					bits := width := 0 ] ].
	output write: bits width: width
]

{ #category : 'private' }
BrotliSymbols >> writeLength: length [

	| symbol |
	symbol := self symbolForLength: length.
	lengthCode write: symbol on: output.
	output write: length - (BlockBases at: symbol + 1) width: (BlockWidths at: symbol + 1)
]

{ #category : 'writing' }
BrotliSymbols >> writeNext [

	| code |
	left = 0 ifTrue: [ self nextBlock ].
	left := left - 1.
	index := index + 1.
	code := (codesOfBlock at: (contexts ifNil: [ 1 ] ifNotNil: [ (contexts at: index) + 1 ])) at: (symbols at: index) + 1.
	output write: (code bitShift: -4) width: (code bitAnd: 15)
]

{ #category : 'writing' }
BrotliSymbols >> writeNext: count [
	"The same for many symbols."

	| todo |
	todo := count.
	[ todo > 0 ] whileTrue: [
			| part |
			left = 0 ifTrue: [ self nextBlock ].
			part := left min: todo.
			contexts ifNil: [ self writePlain: part ] ifNotNil: [ self writeInContext: part ].
			index := index + part.
			left := left - part.
			todo := todo - part ]
]

{ #category : 'private' }
BrotliSymbols >> writePlain: count [

	| table bits width |
	table := codesOfBlock at: 1.
	bits := width := 0.
	index + 1 to: index + count do: [ :place |
			| code |
			code := table at: (symbols at: place) + 1.
			bits := bits + ((code bitShift: -4) bitShift: width).
			width := width + (code bitAnd: 15).
			width > 17 ifTrue: [
					output write: bits width: width.
					bits := width := 0 ] ].
	output write: bits width: width
]
