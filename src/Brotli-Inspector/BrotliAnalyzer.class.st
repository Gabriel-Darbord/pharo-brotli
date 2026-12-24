"
I read Brotli data like any `BrotliDecoder`, but I keep a `BrotliBlockReport` for each meta-block and forget the bytes. `BrotliReport` uses me.
"
Class {
	#name : 'BrotliAnalyzer',
	#superclass : 'BrotliDecoder',
	#instVars : [
		'blocks',
		'block'
	],
	#category : 'Brotli-Inspector',
	#package : 'Brotli-Inspector'
}

{ #category : 'reading' }
BrotliAnalyzer >> analyze [
	"Read everything. The bytes are given to nobody."

	[ self isFinished ] whileFalse: [
			self perform: step.
			delivered := outputEnd ]
]

{ #category : 'commands' }
BrotliAnalyzer >> beginCopy [

	super beginCopy.
	copyLeft > 0 ifTrue: [ block addCopy: copyLeft ]
]

{ #category : 'accessing' }
BrotliAnalyzer >> blocks [

	^ blocks
]

{ #category : 'codes' }
BrotliAnalyzer >> countCodesIn: tablesOfTypes [

	| codes |
	codes := IdentitySet new.
	tablesOfTypes do: [ :tables | codes addAll: tables ].
	^ codes size
]

{ #category : 'initialization' }
BrotliAnalyzer >> initialize [

	super initialize.
	blocks := OrderedCollection new
]

{ #category : 'commands' }
BrotliAnalyzer >> putWordAt: address [

	| before |
	before := outputEnd.
	super putWordAt: address.
	block addWord: outputEnd - before
]

{ #category : 'codes' }
BrotliAnalyzer >> readCodes [

	| first |
	first := self bitPosition.
	super readCodes.
	block addCodes: self bitPosition - first.
	block setLiteralBlocks: literalBlocks count commandBlocks: commandBlocks count distanceBlocks: distanceBlocks count.
	block setLiteralCodes: (self countCodesIn: literalTablesOfTypes) distanceCodes: (self countCodesIn: distanceTablesOfTypes).
	block setPostfixWidth: distanceAlphabet postfixWidth directCount: distanceAlphabet directCount
]

{ #category : 'commands' }
BrotliAnalyzer >> readCommand [

	| first |
	first := self bitPosition.
	super readCommand.
	block addCommand: self bitPosition - first
]

{ #category : 'commands' }
BrotliAnalyzer >> readDistance [

	| first |
	first := self bitPosition.
	super readDistance.
	block addDistance: self bitPosition - first
]

{ #category : 'commands' }
BrotliAnalyzer >> readLiterals [

	| first count |
	first := self bitPosition.
	count := literalsLeft.
	super readLiterals.
	block addLiterals: count - literalsLeft width: self bitPosition - first
]

{ #category : 'steps' }
BrotliAnalyzer >> readMetaBlock [

	| first |
	first := self bitPosition.
	block := BrotliBlockReport new firstBit: first.
	blocks add: block.
	super readMetaBlock.
	block addHeader: self bitPosition - first.
	step == #copyStored ifTrue: [ block beStored: remaining ].
	step == #skipMetadata ifTrue: [ block beMetadata: remaining ].
	step == #readCommands ifTrue: [ block beCompressed: remaining ]
]

{ #category : 'accessing' }
BrotliAnalyzer >> windowSize [

	^ windowSize
]
