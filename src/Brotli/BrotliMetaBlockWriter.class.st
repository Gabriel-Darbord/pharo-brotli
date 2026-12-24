"
I write the commands and the literals of one meta-block with prefix codes that are made for them (RFC 7932, section 9.2).

`write:of:from:to:isLast:` gets the commands, the buffer, and the part of it that the commands give.

- `isSimple`: there is one code for each kind of symbols. Otherwise I choose blocks and contexts too.
- `isThorough`: I also try blocks that begin and end anywhere, see `BrotliFineSplitter`.
- `origin`: the place of the first byte of all data in the buffer. Before it are bytes of a dictionary.
- `distanceSymbolCount`: how many symbols there are for distances.
"
Class {
	#name : 'BrotliMetaBlockWriter',
	#superclass : 'Object',
	#instVars : [
		'output',
		'buffer',
		'commands',
		'start',
		'literals',
		'copies',
		'distances',
		'commandSymbols',
		'contextMode',
		'isSimple',
		'literalBytes',
		'distanceContexts',
		'isThorough',
		'origin',
		'distanceSymbolCount'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
BrotliMetaBlockWriter class >> on: aBitWriter [

	^ self new setOutput: aBitWriter
]

{ #category : 'private' }
BrotliMetaBlockWriter >> chooseBlocks [

	| splitter |
	self chooseLiteralBlocks.
	splitter := isThorough
		            ifTrue: [ BrotliFineSplitter ]
		            ifFalse: [ BrotliSplitter ].
	copies splitWith: (splitter new pieceSize: 1024).
	distances splitWith: (splitter new pieceSize: 512).
	distances contexts: distanceContexts count: 4
]

{ #category : 'private' }
BrotliMetaBlockWriter >> chooseContextMode [
	"There are four ways to make a context of two bytes. Take the one with the smallest result."

	| best least |
	least := SmallInteger maxVal.
	0 to: 3 do: [ :mode |
			| contexts width |
			contextMode := mode.
			contexts := self literalContexts.
			literals contexts: contexts count: 64.
			width := literals widthOfContexts.
			width < least ifTrue: [
					least := width.
					best := mode -> contexts ] ].
	contextMode := best key.
	literals contexts: best value count: 64
]

{ #category : 'private' }
BrotliMetaBlockWriter >> chooseLiteralBlocks [
	"The contexts tell much about a literal already. Often this is worth less when there are several blocks, so compare."

	| best least mode splitters |
	self chooseContextMode.
	best := literals.
	mode := contextMode.
	least := best width.
	splitters := isThorough
		             ifTrue: [
				             {
					             BrotliSplitter.
					             BrotliFineSplitter } ]
		             ifFalse: [ { BrotliSplitter } ].
	splitters do: [ :each |
			literals := BrotliSymbols on: literalBytes size: literalBytes size alphabetSize: 256.
			literals splitWith: (each new pieceSize: 512).
			literals typeCount > 1 ifTrue: [
					| width |
					self chooseContextMode.
					width := literals width.
					width < least ifTrue: [
							least := width.
							mode := contextMode.
							best := literals ] ] ].
	literals := best.
	contextMode := mode
]

{ #category : 'private' }
BrotliMetaBlockWriter >> collectLiterals [

	| insertLengths advances count position |
	insertLengths := commands insertLengths.
	advances := commands advances.
	count := 0.
	1 to: commands size do: [ :index | count := count + (insertLengths at: index) ].
	literalBytes := ByteArray new: count.
	count := 0.
	position := start.
	1 to: commands size do: [ :index |
			| size |
			size := insertLengths at: index.
			size > 0 ifTrue: [
					literalBytes
						replaceFrom: count + 1
						to: count + size
						with: buffer
						startingAt: position + 1.
					count := count + size ].
			position := position + size + (advances at: index) ].
	literals := BrotliSymbols on: literalBytes size: count alphabetSize: 256
]

{ #category : 'private' }
BrotliMetaBlockWriter >> collectSymbols [

	| copyLengths distanceSymbols count |
	commandSymbols := WordArray new: commands size.
	distanceSymbols := WordArray new: commands size.
	distanceContexts := ByteArray new: commands size.
	copyLengths := commands copyLengths.
	count := 0.
	1 to: commands size do: [ :index |
			commandSymbols at: index put: (commands symbolAt: index).
			(commands distanceSymbolAt: index) ifNotNil: [ :symbol |
					count := count + 1.
					distanceSymbols at: count put: symbol.
					distanceContexts at: count put: ((copyLengths at: index) - 2 min: 3) ] ].
	copies := BrotliSymbols on: commandSymbols size: commands size alphabetSize: 704.
	distances := BrotliSymbols on: distanceSymbols size: count alphabetSize: distanceSymbolCount
]

{ #category : 'accessing' }
BrotliMetaBlockWriter >> isLargeWindow: aBoolean [
	"There are more symbols for distances then, see BrotliDistanceAlphabet."

	distanceSymbolCount := aBoolean
		                       ifTrue: [ 140 ]
		                       ifFalse: [ 64 ]
]

{ #category : 'accessing' }
BrotliMetaBlockWriter >> isSimple: aBoolean [
	"Use one prefix code for all literals, one for all commands, and one for all distances."

	isSimple := aBoolean
]

{ #category : 'accessing' }
BrotliMetaBlockWriter >> isThorough: aBoolean [
	"Take more time to choose the blocks. This says nothing if I am simple."

	isThorough := aBoolean
]

{ #category : 'private' }
BrotliMetaBlockWriter >> literalContexts [
	"For each literal, the context that the two bytes before it give (RFC 7932, section 7.1)."

	| insertLengths advances contexts lastByteContexts byteBeforeContexts count position |
	insertLengths := commands insertLengths.
	advances := commands advances.
	lastByteContexts := LastByteContexts at: contextMode + 1.
	byteBeforeContexts := ByteBeforeContexts at: contextMode + 1.
	contexts := ByteArray new: literalBytes size.
	count := 0.
	position := start.
	1 to: commands size do: [ :index |
			| size |
			size := insertLengths at: index.
			size > 0 ifTrue: [
					| lastByte byteBefore |
					lastByte := position > origin
						            ifTrue: [ buffer at: position ]
						            ifFalse: [ 0 ].
					byteBefore := position > (origin + 1)
						              ifTrue: [ buffer at: position - 1 ]
						              ifFalse: [ 0 ].
					position + 1 to: position + size do: [ :place |
							count := count + 1.
							contexts at: count put: ((lastByteContexts at: lastByte + 1) bitOr: (byteBeforeContexts at: byteBefore + 1)).
							byteBefore := lastByte.
							lastByte := buffer at: place ] ].
			position := position + size + (advances at: index) ].
	^ contexts
]

{ #category : 'accessing' }
BrotliMetaBlockWriter >> origin: anInteger [
	"The place of the first byte of the data in the buffer. What is before it does not count for the contexts."

	origin := anInteger
]

{ #category : 'initialization' }
BrotliMetaBlockWriter >> setOutput: aBitWriter [

	output := aBitWriter.
	isSimple := true.
	isThorough := false.
	contextMode := origin := 0.
	distanceSymbolCount := 64
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> write: someCommands of: aByteArray from: first to: last isLast: isLast [
	"The places in the buffer begin at 0. The byte at `last` is not in the meta-block."

	| mark simple |
	commands := someCommands.
	buffer := aByteArray.
	start := first.
	(isSimple or: [ last - first > 16384 ]) ifTrue: [ ^ self writeTo: last isLast: isLast isSimple: isSimple ].
	"For little data, the description of blocks and contexts can be longer than what they save."
	mark := output mark.
	self writeTo: last isLast: isLast isSimple: true.
	simple := output widthSince: mark.
	output goBackTo: mark.
	self writeTo: last isLast: isLast isSimple: false.
	(output widthSince: mark) > simple ifFalse: [ ^ self ].
	output goBackTo: mark.
	self writeTo: last isLast: isLast isSimple: true
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeCodes [
	"The blocks, the context maps and the prefix codes. The four bits for distances say that no symbol stands for one distance."

	literals writeBlocksOn: output.
	copies writeBlocksOn: output.
	distances writeBlocksOn: output.
	output write: 0 width: 6.
	literals typeCount timesRepeat: [ output write: contextMode width: 2 ].
	literals writeContextMap.
	distances writeContextMap.
	literals writeCodes.
	copies writeCodes.
	distances writeCodes
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeCommands [

	| insertLengths copyLengths advances |
	insertLengths := commands insertLengths.
	copyLengths := commands copyLengths.
	advances := commands advances.
	literals begin.
	copies begin.
	distances begin.
	1 to: commands size do: [ :index |
			| symbol |
			symbol := commandSymbols at: index.
			copies writeNext.
			output
				write: (insertLengths at: index) - (InsertBases at: symbol + 1) width: (InsertWidths at: symbol + 1);
				write: (copyLengths at: index) - (CopyBases at: symbol + 1) width: (CopyWidths at: symbol + 1).
			literals writeNext: (insertLengths at: index).
			(symbol > 127 and: [ (advances at: index) > 0 ]) ifTrue: [ self writeDistanceAt: index ] ]
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeDistanceAt: index [

	| code offset width |
	distances writeNext.
	code := commands distanceCodes at: index.
	code < 16 ifTrue: [ ^ self ].
	offset := code - 12.
	width := offset highBit - 2.
	output write: (offset bitAnd: (1 bitShift: width) - 1) width: width
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeHeaderFor: count isLast: isLast isStored: isStored [

	| size nibbles |
	isLast
		ifTrue: [ output write: 1 width: 2 ]
		ifFalse: [ output write: 0 width: 1 ].
	size := count - 1.
	nibbles := size highBit + 3 // 4 max: 4.
	output
		write: nibbles - 4 width: 2;
		write: size width: nibbles * 4.
	isLast ifFalse: [
			output
				write: (isStored
						 ifTrue: [ 1 ]
						 ifFalse: [ 0 ])
				width: 1 ]
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeStored: aByteArray from: first to: last [
	"A meta-block without commands. It cannot be the last one."

	self writeHeaderFor: last - first isLast: false isStored: true.
	output
		fillByte;
		writeBytes: aByteArray from: first + 1 to: last
]

{ #category : 'private' }
BrotliMetaBlockWriter >> writeTo: last isLast: isLast isSimple: hasOneCode [

	self
		collectSymbols;
		collectLiterals.
	hasOneCode ifFalse: [ self chooseBlocks ].
	literals makeCodes.
	copies makeCodes.
	distances makeCodes.
	self
		writeHeaderFor: last - start isLast: isLast isStored: false;
		writeCodes;
		writeCommands
]
