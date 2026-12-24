"
I tell what is in one meta-block of a Brotli file, and how many bits each part of it needs. A `BrotliReport` has one of me for each meta-block.

- `kind`: `#compressed`, `#stored` for bytes that are as they were, `#metadata` for bytes that belong to no output, or `#empty` for the end.
- `firstBit`: my place in the file. `size`: how many bytes I give.
- `headerWidth`, `codesWidth`, `commandsWidth`, `literalsWidth`, `distancesWidth`, `bytesWidth`: my bits. The codes are the block types, the context maps and the prefix codes. The bytes are those of a stored block or of metadata.
- `literalCount`, `copyCount` and `copiedSize`, `wordCount` and `wordsSize`: where the output comes from: single bytes, copies from before, and words of the dictionary.
- `literalBlocks`, `commandBlocks`, `distanceBlocks`: how many types of blocks. `literalCodes`, `distanceCodes`: how many prefix codes.
- `postfixWidth`, `directCount`: the two numbers of the alphabet for distances (RFC 7932, section 4).
"
Class {
	#name : 'BrotliBlockReport',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'firstBit',
		'headerWidth',
		'codesWidth',
		'commandsWidth',
		'literalsWidth',
		'distancesWidth',
		'bytesWidth',
		'size',
		'commandCount',
		'literalCount',
		'copyCount',
		'wordCount',
		'copiedSize',
		'wordsSize',
		'literalBlocks',
		'commandBlocks',
		'distanceBlocks',
		'literalCodes',
		'distanceCodes',
		'postfixWidth',
		'directCount'
	],
	#category : 'Brotli-Inspector',
	#package : 'Brotli-Inspector'
}

{ #category : 'adding' }
BrotliBlockReport >> addCodes: width [

	codesWidth := codesWidth + width
]

{ #category : 'adding' }
BrotliBlockReport >> addCommand: width [

	commandCount := commandCount + 1.
	commandsWidth := commandsWidth + width
]

{ #category : 'adding' }
BrotliBlockReport >> addCopy: count [

	copyCount := copyCount + 1.
	copiedSize := copiedSize + count
]

{ #category : 'adding' }
BrotliBlockReport >> addDistance: width [

	distancesWidth := distancesWidth + width
]

{ #category : 'adding' }
BrotliBlockReport >> addHeader: width [
	"The codes are counted on their own."

	headerWidth := width - codesWidth
]

{ #category : 'adding' }
BrotliBlockReport >> addLiterals: count width: width [

	literalCount := literalCount + count.
	literalsWidth := literalsWidth + width
]

{ #category : 'adding' }
BrotliBlockReport >> addWord: count [

	wordCount := wordCount + 1.
	wordsSize := wordsSize + count
]

{ #category : 'initialization' }
BrotliBlockReport >> beCompressed: count [

	kind := #compressed.
	size := count
]

{ #category : 'initialization' }
BrotliBlockReport >> beMetadata: count [

	kind := #metadata.
	bytesWidth := count * 8
]

{ #category : 'initialization' }
BrotliBlockReport >> beStored: count [

	kind := #stored.
	size := count.
	bytesWidth := count * 8
]

{ #category : 'accessing' }
BrotliBlockReport >> bytesWidth [

	^ bytesWidth
]

{ #category : 'accessing' }
BrotliBlockReport >> codesWidth [

	^ codesWidth
]

{ #category : 'accessing' }
BrotliBlockReport >> commandBlocks [

	^ commandBlocks
]

{ #category : 'accessing' }
BrotliBlockReport >> commandCount [

	^ commandCount
]

{ #category : 'accessing' }
BrotliBlockReport >> commandsWidth [

	^ commandsWidth
]

{ #category : 'accessing' }
BrotliBlockReport >> copiedSize [

	^ copiedSize
]

{ #category : 'accessing' }
BrotliBlockReport >> copyCount [

	^ copyCount
]

{ #category : 'accessing' }
BrotliBlockReport >> directCount [

	^ directCount
]

{ #category : 'accessing' }
BrotliBlockReport >> distanceBlocks [

	^ distanceBlocks
]

{ #category : 'accessing' }
BrotliBlockReport >> distanceCodes [

	^ distanceCodes
]

{ #category : 'accessing' }
BrotliBlockReport >> distancesWidth [

	^ distancesWidth
]

{ #category : 'accessing' }
BrotliBlockReport >> firstBit [

	^ firstBit
]

{ #category : 'initialization' }
BrotliBlockReport >> firstBit: anInteger [

	firstBit := anInteger
]

{ #category : 'accessing' }
BrotliBlockReport >> headerWidth [

	^ headerWidth
]

{ #category : 'initialization' }
BrotliBlockReport >> initialize [

	super initialize.
	kind := #empty.
	firstBit := size := 0.
	headerWidth := codesWidth := commandsWidth := literalsWidth := distancesWidth := bytesWidth := 0.
	commandCount := literalCount := copyCount := wordCount := copiedSize := wordsSize := 0.
	literalBlocks := commandBlocks := distanceBlocks := literalCodes := distanceCodes := 0.
	postfixWidth := directCount := 0
]

{ #category : 'accessing' }
BrotliBlockReport >> kind [

	^ kind
]

{ #category : 'accessing' }
BrotliBlockReport >> literalBlocks [

	^ literalBlocks
]

{ #category : 'accessing' }
BrotliBlockReport >> literalCodes [

	^ literalCodes
]

{ #category : 'accessing' }
BrotliBlockReport >> literalCount [

	^ literalCount
]

{ #category : 'accessing' }
BrotliBlockReport >> literalsWidth [

	^ literalsWidth
]

{ #category : 'accessing' }
BrotliBlockReport >> postfixWidth [

	^ postfixWidth
]

{ #category : 'initialization' }
BrotliBlockReport >> setLiteralBlocks: literals commandBlocks: commands distanceBlocks: distances [

	literalBlocks := literals.
	commandBlocks := commands.
	distanceBlocks := distances
]

{ #category : 'initialization' }
BrotliBlockReport >> setLiteralCodes: literals distanceCodes: distances [

	literalCodes := literals.
	distanceCodes := distances
]

{ #category : 'initialization' }
BrotliBlockReport >> setPostfixWidth: width directCount: count [

	postfixWidth := width.
	directCount := count
]

{ #category : 'accessing' }
BrotliBlockReport >> size [

	^ size
]

{ #category : 'accessing' }
BrotliBlockReport >> storedSize [
	"The bytes of the original that are in the file as they are."

	^ kind = #stored
		  ifTrue: [ size ]
		  ifFalse: [ 0 ]
]

{ #category : 'accessing' }
BrotliBlockReport >> width [
	"All my bits. After the header of a stored block, up to seven bits fill the byte: they are in `headerWidth`."

	^ headerWidth + codesWidth + commandsWidth + literalsWidth + distancesWidth + bytesWidth
]

{ #category : 'accessing' }
BrotliBlockReport >> wordCount [

	^ wordCount
]

{ #category : 'accessing' }
BrotliBlockReport >> wordsSize [

	^ wordsSize
]
