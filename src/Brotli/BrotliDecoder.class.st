"
I read Brotli data and make the original bytes from it (RFC 7932).

	(BrotliDecoder onBytes: (Brotli compress: 'Hello' utf8Encoded)) upToEnd utf8Decoded. ""'Hello'""

The data is a header and then meta-blocks. A meta-block has its own prefix codes, and then commands. A command says: write some literals, then copy some bytes from a distance behind. A distance that is longer than what I have written names a word of the dictionary.

I work in steps. `step` is the name of my next one. A step stops when `output` is full, and goes on later from the same place. It also stops when there is something to deliver and the next command could need bytes that are not here yet. So a reader of a slow connection gets each byte as early as possible.

A step that was stopped in the middle cannot go on. So `failure` is a block that signals an error, and it is there before the first step begins. Only when the steps have come to their end, I forget it. As long as it is there, each read signals the error, also a read in the handler of an error of the source.

`output` has the last bytes that I wrote, up to `outputEnd`. The first `delivered` of them were given away, and the ones up to `readable` can be. The bytes after `readable` are of steps that are not at their end. When it is full, I first make it larger, and then I drop the oldest bytes: `windowSize` bytes must stay, because a distance can go back so far. It grows only with the bytes that I really wrote. So data that lies about its size does not get memory. If `keepsAll` is true, I never drop anything.

A step stops at `outputLimit`. After it there is room for one word of the dictionary.

`copyLength` is the second part of a command that has not begun yet, and `copyLeft` is what is left of one that has begun.
"
Class {
	#name : 'BrotliDecoder',
	#superclass : 'BrotliBitReader',
	#instVars : [
		'step',
		'output',
		'outputEnd',
		'outputLimit',
		'delivered',
		'discarded',
		'maximumSize',
		'allowsLargeWindow',
		'isLarge',
		'windowSize',
		'dictionary',
		'prefix',
		'isLast',
		'remaining',
		'literalBlocks',
		'commandBlocks',
		'distanceBlocks',
		'literalsInBlock',
		'commandsInBlock',
		'distancesInBlock',
		'literalModes',
		'literalTablesOfTypes',
		'commandTables',
		'distanceTablesOfTypes',
		'distanceAlphabet',
		'literalTables',
		'literalTable',
		'lastByteContexts',
		'byteBeforeContexts',
		'commandTable',
		'distanceTables',
		'literalsLeft',
		'copyLeft',
		'prefixPlace',
		'distance',
		'lastDistance',
		'secondDistance',
		'thirdDistance',
		'fourthDistance',
		'copyLength',
		'usesLastDistance',
		'keepsAll',
		'failure',
		'readable'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Reading',
	#package : 'Brotli',
	#tag : 'Reading'
}

{ #category : 'accessing' }
BrotliDecoder >> allowsLargeWindow: aBoolean [
	"Large windows are an extension (RFC 9841). Such data can need a gigabyte of memory."

	allowsLargeWindow := aBoolean
]

{ #category : 'testing' }
BrotliDecoder >> atEnd [
	"Tell if there is nothing more to give away. This can need another step."

	self decode.
	^ readable = delivered
]

{ #category : 'commands' }
BrotliDecoder >> beginCopy [

	| reach |
	usesLastDistance ifFalse: [ self readDistance ].
	usesLastDistance ifTrue: [ distance := lastDistance ].
	reach := discarded + outputEnd min: windowSize.
	distance > reach ifTrue: [
			distance > (reach + prefix size) ifTrue: [ ^ self putWordAt: distance - reach - prefix size - 1 ].
			prefixPlace := prefix size - (distance - reach) + 1.
			prefixPlace + copyLength - 1 > prefix size ifTrue: [ self signalError: 'A copy goes over the end of the dictionary' ] ].
	usesLastDistance ifFalse: [
			fourthDistance := thirdDistance.
			thirdDistance := secondDistance.
			secondDistance := lastDistance.
			lastDistance := distance ].
	self take: copyLength.
	copyLeft := copyLength.
	copyLength := 0
]

{ #category : 'commands' }
BrotliDecoder >> byteBefore: count [
	"Before the first byte there are zeros."

	^ outputEnd >= count
		  ifTrue: [ output at: outputEnd - count + 1 ]
		  ifFalse: [ 0 ]
]

{ #category : 'accessing' }
BrotliDecoder >> capacity [
	"The number of bytes that I can keep now."

	^ output size
]

{ #category : 'reading' }
BrotliDecoder >> checkNothingFollows [
	"Only at the end of the data. The data itself is right, so this error does not stop me."

	self decode.
	(index < limit or: [ source isNotNil and: [ source atEnd not ] ]) ifTrue: [
		BrotliError signal: 'There are more bytes after the end of the data' atBit: self bitPosition ]
]

{ #category : 'steps' }
BrotliDecoder >> checkSize [

	(maximumSize isNotNil and: [ discarded + outputEnd + remaining > maximumSize ]) ifFalse: [ ^ self ].
	self signal: BrotliLimitError with: ('The original is larger than the {1} bytes allowed' format: { maximumSize })
]

{ #category : 'commands' }
BrotliDecoder >> continueCopy [

	| count |
	count := copyLeft min: outputLimit - outputEnd.
	count > 0 ifFalse: [ ^ self ].
	prefixPlace > 0
		ifTrue: [
				output
					replaceFrom: outputEnd + 1
					to: outputEnd + count
					with: prefix
					startingAt: prefixPlace.
				prefixPlace := count = copyLeft
					               ifTrue: [ 0 ]
					               ifFalse: [ prefixPlace + count ] ]
		ifFalse: [
				count > distance
					ifTrue: [ self repeat: count ]
					ifFalse: [
							output
								replaceFrom: outputEnd + 1
								to: outputEnd + count
								with: output
								startingAt: outputEnd - distance + 1 ] ].
	outputEnd := outputEnd + count.
	copyLeft := copyLeft - count
]

{ #category : 'steps' }
BrotliDecoder >> copyStored [
	"The bytes are in the data as they are."

	| count |
	self makeRoom.
	index < limit ifFalse: [ self fillBuffer ].
	count := (remaining min: limit - index) min: outputLimit - outputEnd.
	output
		replaceFrom: outputEnd + 1
		to: outputEnd + count
		with: buffer
		startingAt: index + 1.
	outputEnd := outputEnd + count.
	index := index + count.
	remaining := remaining - count.
	remaining = 0 ifTrue: [ step := #readMetaBlock ]
]

{ #category : 'reading' }
BrotliDecoder >> decode [
	"Go on until there is something to deliver, or until the end."

	delivered < readable ifTrue: [ ^ self ].
	self runSteps: [ [ outputEnd > delivered or: [ self isFinished ] ] whileFalse: [ self perform: step ] ]
]

{ #category : 'reading' }
BrotliDecoder >> decompress [
	"Answer all the bytes at once, and accept nothing after the end of the data."

	keepsAll := true.
	self runSteps: [ [ self isFinished ] whileFalse: [ self perform: step ] ].
	self checkNothingFollows.
	^ outputEnd = output size
		  ifTrue: [ output ]
		  ifFalse: [ output copyFrom: 1 to: outputEnd ]
]

{ #category : 'accessing' }
BrotliDecoder >> dictionary [

	^ dictionary ifNil: [ dictionary := BrotliDictionary builtIn ]
]

{ #category : 'accessing' }
BrotliDecoder >> dictionary: aBrotliDictionary [
	"Only the dictionary that the writer used gives the right bytes."

	dictionary := aBrotliDictionary.
	prefix := aBrotliDictionary prefix
]

{ #category : 'commands' }
BrotliDecoder >> distanceNear: symbol [
	"Symbols 1 to 15 are for the last four distances, and for numbers close to the last two (RFC 7932, section 4)."

	| near |
	symbol = 1 ifTrue: [ ^ secondDistance ].
	symbol = 2 ifTrue: [ ^ thirdDistance ].
	symbol = 3 ifTrue: [ ^ fourthDistance ].
	near := symbol < 10
		        ifTrue: [ lastDistance + (#( -1 1 -2 2 -3 3 ) at: symbol - 3) ]
		        ifFalse: [ secondDistance + (#( -1 1 -2 2 -3 3 ) at: symbol - 9) ].
	near > 0 ifFalse: [ self signalError: 'A distance is not positive' ].
	^ near
]

{ #category : 'codes' }
BrotliDecoder >> divide: contextMap into: count from: tables [
	"Answer an array for each block type. It has the table for each context."

	^ (0 to: contextMap size - 1 by: count) collect: [ :start |
		  (1 to: count) collect: [ :context | tables at: (contextMap at: start + context) + 1 ] ]
]

{ #category : 'output' }
BrotliDecoder >> dropOldest [

	| dropped |
	dropped := outputEnd - windowSize.
	output
		replaceFrom: 1
		to: windowSize
		with: output
		startingAt: dropped + 1.
	outputEnd := windowSize.
	readable := delivered := delivered - dropped.
	discarded := discarded + dropped
]

{ #category : 'steps' }
BrotliDecoder >> endMetaBlock [

	isLast
		ifTrue: [ self finish ]
		ifFalse: [ step := #readMetaBlock ]
]

{ #category : 'codes' }
BrotliDecoder >> fillContextMap: map with: table longestRun: longest [
	"The symbols from 1 to `longest` are for runs of zeros. The run has 2 to the power of the symbol zeros, and some more."

	| place |
	place := 1.
	[ place <= map size ] whileTrue: [
			| symbol |
			symbol := self readSymbol: table.
			(symbol between: 1 and: longest)
				ifTrue: [
						place := place + (1 bitShift: symbol) + (self readBits: symbol).
						place > (map size + 1) ifTrue: [ self signalError: 'A context map is too long' ] ]
				ifFalse: [
						symbol > 0 ifTrue: [ map at: place put: symbol - longest ].
						place := place + 1 ] ]
]

{ #category : 'steps' }
BrotliDecoder >> finish [

	self
		skipPadding;
		unfillBytes.
	step := #finished
]

{ #category : 'output' }
BrotliDecoder >> growTo: size [

	| larger |
	larger := ByteArray new: size + self slack.
	larger
		replaceFrom: 1
		to: outputEnd
		with: output
		startingAt: 1.
	output := larger.
	outputLimit := size
]

{ #category : 'initialization' }
BrotliDecoder >> initialize [

	super initialize.
	step := #readHeader.
	output := #[  ].
	outputEnd := outputLimit := 0.
	delivered := readable := discarded := 0.
	keepsAll := false.
	prefix := #[  ].
	allowsLargeWindow := false.
	isLarge := false.
	literalsLeft := 0.
	copyLength := 0.
	copyLeft := 0.
	prefixPlace := 0.
	lastDistance := 4.
	secondDistance := 11.
	thirdDistance := 15.
	fourthDistance := 16
]

{ #category : 'testing' }
BrotliDecoder >> isFinished [

	^ step == #finished
]

{ #category : 'output' }
BrotliDecoder >> makeRoom [
	"Before this, everything was delivered. Grow until the window and some more fit in, and then forget the oldest bytes."

	| capacity size |
	outputEnd < outputLimit ifTrue: [ ^ self ].
	capacity := windowSize + (windowSize // 4 max: 65536).
	(keepsAll not and: [ outputLimit >= capacity ]) ifTrue: [ ^ self dropOldest ].
	size := outputEnd * 2 max: outputEnd + 65536.
	isLast ifTrue: [ size := size min: outputEnd + remaining + literalsLeft + copyLeft ].
	keepsAll ifFalse: [ size := size min: capacity ].
	self growTo: size
]

{ #category : 'accessing' }
BrotliDecoder >> maximumSize: anInteger [
	"The original must not have more than so many bytes."

	maximumSize := anInteger
]

{ #category : 'testing' }
BrotliDecoder >> mustDeliver [
	"Tell if the next command could wait for the source while there is something to deliver."

	^ limit - index < 32 and: [ outputEnd > delivered and: [ source isNotNil ] ]
]

{ #category : 'reading' }
BrotliDecoder >> next [

	delivered < readable ifFalse: [ self atEnd ifTrue: [ ^ nil ] ].
	delivered := delivered + 1.
	^ output at: delivered
]

{ #category : 'reading' }
BrotliDecoder >> peek [

	^ self atEnd
		  ifTrue: [ nil ]
		  ifFalse: [ output at: delivered + 1 ]
]

{ #category : 'accessing' }
BrotliDecoder >> position [
	"The number of bytes given away so far."

	^ discarded + delivered
]

{ #category : 'commands' }
BrotliDecoder >> putWordAt: address [
	"The distance goes back too far, so it is a word of the dictionary (RFC 7932, section 8)."

	| end |
	distance > BrotliDistanceAlphabet maximumDistance ifTrue: [ self signalError: 'A distance is too large' ].
	end := (copyLength between: 4 and: 31) ifTrue: [
			       self dictionary
				       putAt: address
				       length: copyLength
				       context: ((lastByteContexts at: (self byteBefore: 1) + 1) bitOr: (byteBeforeContexts at: (self byteBefore: 2) + 1))
				       into: output
				       after: outputEnd
				       ifAbsent: [ ] ].
	(end isNil or: [ end = outputEnd and: [ distance <= 120 ] ]) ifTrue: [
		self signalError: 'A distance goes back before the first byte, and it is not a word of the dictionary' ].
	self take: end - outputEnd.
	outputEnd := end.
	copyLength := 0
]

{ #category : 'codes' }
BrotliDecoder >> readCodes [
	"The header of a compressed meta-block goes on with everything that its commands need (RFC 7932, section 9.2)."

	literalsInBlock := (literalBlocks := BrotliBlockSwitch new) readFrom: self.
	commandsInBlock := (commandBlocks := BrotliBlockSwitch new) readFrom: self.
	distancesInBlock := (distanceBlocks := BrotliBlockSwitch new) readFrom: self.
	self
		readDistanceAlphabet;
		readContextsAndTables;
		useLiteralBlock;
		useCommandBlock;
		useDistanceBlock
]

{ #category : 'commands' }
BrotliDecoder >> readCommand [
	"RFC 7932, section 5. The first 128 symbols use the last distance again. Most commands have no additional bits."

	| place width |
	commandsInBlock = 0 ifTrue: [ self switchCommandBlock ].
	commandsInBlock := commandsInBlock - 1.
	place := (self readSymbol: commandTable) + 1.
	usesLastDistance := place <= 128.
	literalsLeft := InsertBases at: place.
	width := InsertWidths at: place.
	width > 0 ifTrue: [ literalsLeft := literalsLeft + (self readBits: width) ].
	copyLength := CopyBases at: place.
	width := CopyWidths at: place.
	width > 0 ifTrue: [ copyLength := copyLength + (self readBits: width) ].
	self take: literalsLeft
]

{ #category : 'commands' }
BrotliDecoder >> readCommands [
	"A command has two parts. The second part of the last command does not count if there is nothing more to write."

	self makeRoom.
	[
		copyLength = 0 ifTrue: [
				copyLeft > 0 ifTrue: [
						self continueCopy.
						copyLeft > 0 ifTrue: [ ^ self ] ].
				remaining = 0 ifTrue: [ ^ self endMetaBlock ].
				self mustDeliver ifTrue: [ ^ self ].
				self readCommand ].
		literalsLeft > 0 ifTrue: [
				self readLiterals.
				literalsLeft > 0 ifTrue: [ ^ self ] ].
		remaining = 0
			ifTrue: [ copyLength := 0 ]
			ifFalse: [ self beginCopy ] ] repeat
]

{ #category : 'codes' }
BrotliDecoder >> readContextMapOfSize: size trees: count [
	"RFC 7932, section 7.3"

	| map longest table |
	map := ByteArray new: size.
	count = 1 ifTrue: [ ^ map ].
	longest := (self readBits: 1) = 0
		           ifTrue: [ 0 ]
		           ifFalse: [ (self readBits: 4) + 1 ].
	table := self readPrefixCodeOf: count + longest.
	self fillContextMap: map with: table longestRun: longest.
	(self readBits: 1) = 1 ifTrue: [ self undoMoveToFront: map ].
	^ map
]

{ #category : 'codes' }
BrotliDecoder >> readContextsAndTables [

	| literalCount literalMap distanceCount distanceMap literals distances |
	literalModes := (1 to: literalBlocks count) collect: [ :each | self readBits: 2 ].
	literalCount := self readCount.
	literalMap := self readContextMapOfSize: literalBlocks count * 64 trees: literalCount.
	distanceCount := self readCount.
	distanceMap := self readContextMapOfSize: distanceBlocks count * 4 trees: distanceCount.
	literals := self readTables: literalCount of: 256 upTo: 256.
	commandTables := self readTables: commandBlocks count of: 704 upTo: 704.
	distances := self readTables: distanceCount of: distanceAlphabet size upTo: distanceAlphabet limit.
	literalTablesOfTypes := self divide: literalMap into: 64 from: literals.
	distanceTablesOfTypes := self divide: distanceMap into: 4 from: distances
]

{ #category : 'commands' }
BrotliDecoder >> readDistance [

	| symbol |
	distancesInBlock = 0 ifTrue: [ self switchDistanceBlock ].
	distancesInBlock := distancesInBlock - 1.
	symbol := self readSymbol: (distanceTables at: (copyLength - 1 min: 4)).
	symbol = 0 ifTrue: [
			usesLastDistance := true.
			^ self ].
	distance := symbol < 16
		            ifTrue: [ self distanceNear: symbol ]
		            ifFalse: [
				            (distanceAlphabet bases at: symbol - 15)
				            + ((self readBits: (distanceAlphabet widths at: symbol - 15)) bitShift: distanceAlphabet postfixWidth) ]
]

{ #category : 'codes' }
BrotliDecoder >> readDistanceAlphabet [

	| postfixWidth directCount |
	postfixWidth := self readBits: 2.
	directCount := (self readBits: 4) bitShift: postfixWidth.
	(distanceAlphabet isNotNil and: [ distanceAlphabet hasPostfixWidth: postfixWidth directCount: directCount ]) ifFalse: [
		distanceAlphabet := BrotliDistanceAlphabet postfixWidth: postfixWidth directCount: directCount isLarge: isLarge ]
]

{ #category : 'steps' }
BrotliDecoder >> readHeader [

	windowSize := (1 bitShift: self readWindowWidth) - 16.
	step := #readMetaBlock
]

{ #category : 'reading' }
BrotliDecoder >> readInto: aCollection startingAt: start count: count [
	"Answer how many bytes there were. It is less than `count` only at the end."

	| done |
	done := 0.
	[ done < count and: [ self atEnd not ] ] whileTrue: [
		done := done + (self readSomeInto: aCollection startingAt: start + done count: count - done) ].
	^ done
]

{ #category : 'steps' }
BrotliDecoder >> readLargeWindowWidth [

	| width |
	allowsLargeWindow ifFalse: [ self signalError: 'The window size is wrong, or it is a large window, which must be allowed first' ].
	isLarge := true.
	(self readBits: 1) = 0 ifFalse: [ self signalError: 'The window size is wrong' ].
	width := self readBits: 6.
	(width between: 10 and: 30) ifFalse: [ self signalError: 'The window size is wrong' ].
	^ width
]

{ #category : 'commands' }
BrotliDecoder >> readLiterals [

	| count |
	[ literalsLeft > 0 ] whileTrue: [
			count := outputLimit - outputEnd min: literalsLeft.
			self mustDeliver ifTrue: [ count := count min: (limit - index) * 8 // 15 ].
			count > 0 ifFalse: [ ^ self ].
			literalsInBlock = 0 ifTrue: [ self switchLiteralBlock ].
			count := count min: literalsInBlock.
			literalTable ifNil: [ self readLiteralsInContext: count ] ifNotNil: [ self readPlainLiterals: count ].
			outputEnd := outputEnd + count.
			literalsInBlock := literalsInBlock - count.
			literalsLeft := literalsLeft - count ]
]

{ #category : 'commands' }
BrotliDecoder >> readLiteralsInContext: count [
	"The two bytes before a literal choose its code. For the rest, see readPlainLiterals:."

	| last before word left entry length table |
	last := self byteBefore: 1.
	before := self byteBefore: 2.
	word := bits.
	left := bitCount.
	outputEnd + 1 to: outputEnd + count do: [ :place |
			table := literalTables at: ((lastByteContexts at: last + 1) bitOr: (byteBeforeContexts at: before + 1)) + 1.
			left < 15 ifTrue: [
					index + 4 <= limit
						ifTrue: [
								word := word + ((buffer uint32AtOffset: index) bitShift: left).
								index := index + 4.
								left := left + 32 ]
						ifFalse: [
								bits := word.
								bitCount := left.
								self fillForSymbol: table.
								word := bits.
								left := bitCount ] ].
			entry := table at: (word bitAnd: 511) + 1.
			entry < 0 ifTrue: [
				entry := table at: (0 - entry bitShift: -4) + ((word bitShift: -9) bitAnd: (1 bitShift: (0 - entry bitAnd: 15)) - 1) ].
			length := entry bitAnd: 15.
			word := word bitShift: 0 - length.
			left := left - length.
			before := last.
			last := entry bitShift: -4.
			output at: place put: last ].
	bits := word.
	bitCount := left
]

{ #category : 'steps' }
BrotliDecoder >> readMetaBlock [
	"RFC 7932, section 9.2"

	| nibbles |
	isLast := (self readBits: 1) = 1.
	(isLast and: [ (self readBits: 1) = 1 ]) ifTrue: [ ^ self finish ].
	nibbles := (self readBits: 2) + 4.
	nibbles = 7 ifTrue: [ ^ self readMetadataSize ].
	remaining := self readSizeOf: nibbles width: 4.
	self checkSize.
	(isLast not and: [ (self readBits: 1) = 1 ]) ifTrue: [
			self
				skipPadding;
				unfillBytes.
			step := #copyStored.
			^ self ].
	self readCodes.
	step := #readCommands
]

{ #category : 'steps' }
BrotliDecoder >> readMetadataSize [
	"Metadata is for other programs. It gives no output."

	| count |
	(self readBits: 1) = 0 ifFalse: [ self signalError: 'The header of a meta-block is wrong' ].
	count := self readBits: 2.
	remaining := count = 0
		             ifTrue: [ 0 ]
		             ifFalse: [ self readSizeOf: count width: 8 ].
	self
		skipPadding;
		unfillBytes.
	step := #skipMetadata
]

{ #category : 'commands' }
BrotliDecoder >> readPlainLiterals: count [
	"All of them have the same code. The bits are in a temporary variable, because this is the most frequent loop."

	| table word left entry length |
	table := literalTable.
	word := bits.
	left := bitCount.
	outputEnd + 1 to: outputEnd + count do: [ :place |
			left < 15 ifTrue: [
					index + 4 <= limit
						ifTrue: [
								word := word + ((buffer uint32AtOffset: index) bitShift: left).
								index := index + 4.
								left := left + 32 ]
						ifFalse: [
								bits := word.
								bitCount := left.
								self fillForSymbol: table.
								word := bits.
								left := bitCount ] ].
			entry := table at: (word bitAnd: 511) + 1.
			entry < 0 ifTrue: [
				entry := table at: (0 - entry bitShift: -4) + ((word bitShift: -9) bitAnd: (1 bitShift: (0 - entry bitAnd: 15)) - 1) ].
			length := entry bitAnd: 15.
			word := word bitShift: 0 - length.
			left := left - length.
			output at: place put: (entry bitShift: -4) ].
	bits := word.
	bitCount := left
]

{ #category : 'steps' }
BrotliDecoder >> readSizeOf: count width: width [
	"Read a size in so many parts, the lowest one first. The shortest form must be used, so the last part is not 0."

	| size part |
	size := part := 0.
	0 to: count - 1 do: [ :each |
			part := self readBits: width.
			size := size + (part bitShift: each * width) ].
	(part = 0 and: [
			 count > (width = 4
				  ifTrue: [ 4 ]
				  ifFalse: [ 1 ]) ]) ifTrue: [ self signalError: 'A size has too many digits' ].
	^ size + 1
]

{ #category : 'reading' }
BrotliDecoder >> readSomeInto: aCollection startingAt: start count: count [
	"Give what is there. Wait only if there is nothing. Answer how many bytes there were, or 0 at the end."

	| size |
	self decode.
	size := readable - delivered min: count.
	aCollection
		replaceFrom: start
		to: start + size - 1
		with: output
		startingAt: delivered + 1.
	delivered := delivered + size.
	^ size
]

{ #category : 'codes' }
BrotliDecoder >> readTables: count of: alphabetSize upTo: symbolLimit [

	^ (1 to: count) collect: [ :each | self readPrefixCodeOf: alphabetSize upTo: symbolLimit ]
]

{ #category : 'steps' }
BrotliDecoder >> readWindowWidth [
	"RFC 7932, section 9.1"

	| code |
	(self readBits: 1) = 0 ifTrue: [ ^ 16 ].
	code := self readBits: 3.
	code > 0 ifTrue: [ ^ 17 + code ].
	code := self readBits: 3.
	code = 0 ifTrue: [ ^ 17 ].
	code > 1 ifTrue: [ ^ 8 + code ].
	^ self readLargeWindowWidth
]

{ #category : 'commands' }
BrotliDecoder >> repeat: count [
	"The copy is longer than its distance, so it repeats what it writes. Each piece is twice as long as the one before it."

	| start done piece |
	start := outputEnd - distance + 1.
	done := 0.
	[ done < count ] whileTrue: [
			piece := distance + done min: count - done.
			output
				replaceFrom: outputEnd + done + 1
				to: outputEnd + done + piece
				with: output
				startingAt: start.
			done := done + piece ]
]

{ #category : 'steps' }
BrotliDecoder >> runSteps: aBlock [
	"`failure` is there while the steps run, and stays if they do not come to their end. So nobody can go on from the middle of a step: not after an error, not in its handler, and not from another process."

	failure ifNotNil: [ ^ failure value ].
	failure := [ BrotliError signal: 'An earlier read was stopped in the middle of the data' atBit: self bitPosition ].
	aBlock value.
	failure := nil.
	readable := outputEnd
]

{ #category : 'errors' }
BrotliDecoder >> signal: anErrorClass with: aString [
	"From now on, each read signals this error."

	| place |
	place := self bitPosition.
	failure := [ anErrorClass signal: aString atBit: place ].
	^ failure value
]

{ #category : 'steps' }
BrotliDecoder >> skipMetadata [

	| count |
	[ remaining > 0 ] whileTrue: [
			index < limit ifFalse: [ self fillBuffer ].
			count := remaining min: limit - index.
			index := index + count.
			remaining := remaining - count ].
	self endMetaBlock
]

{ #category : 'output' }
BrotliDecoder >> slack [
	"Room for the longest word of a dictionary."

	^ BrotliDictionary largestAddition + 31
]

{ #category : 'blocks' }
BrotliDecoder >> switchCommandBlock [

	commandsInBlock := commandBlocks readNextFrom: self.
	self useCommandBlock
]

{ #category : 'blocks' }
BrotliDecoder >> switchDistanceBlock [

	distancesInBlock := distanceBlocks readNextFrom: self.
	self useDistanceBlock
]

{ #category : 'blocks' }
BrotliDecoder >> switchLiteralBlock [

	literalsInBlock := literalBlocks readNextFrom: self.
	self useLiteralBlock
]

{ #category : 'commands' }
BrotliDecoder >> take: count [
	"So many bytes of the meta-block are now accounted for."

	remaining := remaining - count.
	remaining < 0 ifTrue: [ self signalError: 'A meta-block is longer than its size' ]
]

{ #category : 'codes' }
BrotliDecoder >> undoMoveToFront: map [
	"Each value is a place in a list. The number at that place then moves to the front of the list."

	| list |
	list := (0 to: 255) asByteArray.
	1 to: map size do: [ :each |
			| place value |
			place := map at: each.
			value := list at: place + 1.
			map at: each put: value.
			place > 0 ifTrue: [
					list
						replaceFrom: 2
						to: place + 1
						with: (list copyFrom: 1 to: place)
						startingAt: 1.
					list at: 1 put: value ] ]
]

{ #category : 'reading' }
BrotliDecoder >> upToEnd [

	^ ByteArray streamContents: [ :stream |
			  [ self atEnd ] whileFalse: [
					  stream next: readable - delivered putAll: output startingAt: delivered + 1.
					  delivered := readable ] ]
]

{ #category : 'blocks' }
BrotliDecoder >> useCommandBlock [

	commandTable := commandTables at: commandBlocks type + 1
]

{ #category : 'blocks' }
BrotliDecoder >> useDistanceBlock [

	distanceTables := distanceTablesOfTypes at: distanceBlocks type + 1
]

{ #category : 'blocks' }
BrotliDecoder >> useLiteralBlock [

	| mode |
	literalTables := literalTablesOfTypes at: literalBlocks type + 1.
	literalTable := (literalTables allSatisfy: [ :each | each == literalTables first ]) ifTrue: [ literalTables first ].
	mode := (literalModes at: literalBlocks type + 1) + 1.
	lastByteContexts := LastByteContexts at: mode.
	byteBeforeContexts := ByteBeforeContexts at: mode
]
