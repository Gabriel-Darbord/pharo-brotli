"
I find bytes that were there before, and make the commands that copy them. Each of my subclasses has another answer to the question how much time that is worth.

- `buffer`: the bytes to write, and those before them, as far as they are kept. My places in it begin at 0.
- `window`: how far back a copy can reach.
- `prefixSize`: how many bytes at the beginning of the buffer come from the dictionary of the user.
- `dictionarySize`: how many bytes that dictionary has. The distances of its words begin after them.
- `period`: a power of 2. Two places that a copy can reach are never the same modulo this number, so it is enough for a table of places.
- `commands`: what I found.
- `table`: for the hash of some bytes, a place where they were.
- `finder`: finds words of the dictionary. Nil if nobody asks for them.
"
Class {
	#name : 'BrotliMatcher',
	#superclass : 'Object',
	#instVars : [
		'buffer',
		'window',
		'prefixSize',
		'commands',
		'table',
		'forgotten',
		'dictionarySize',
		'period',
		'finder'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
BrotliMatcher class >> ofLevel: level [
	"The levels are those of `BrotliEncoder`."

	level = 1 ifTrue: [ ^ BrotliFastMatcher new ].
	level = 2 ifTrue: [ ^ BrotliChainMatcher new depth: 8 ].
	level = 3 ifTrue: [
			^ BrotliChainMatcher new
				  depth: 32;
				  finder: BrotliWordFinder builtIn ].
	^ BrotliOptimalMatcher new finder: BrotliWordCollector builtIn
]

{ #category : 'accessing' }
BrotliMatcher >> buffer: aByteArray [

	buffer := aByteArray
]

{ #category : 'accessing' }
BrotliMatcher >> commands [

	^ commands
]

{ #category : 'accessing' }
BrotliMatcher >> dictionary: aBrotliDictionary prefixSize: anInteger [
	"The buffer begins with so many bytes of the dictionary, the last ones that it has."

	prefixSize := anInteger.
	dictionarySize := aBrotliDictionary prefix size.
	self setPeriod.
	finder ifNil: [ ^ self ].
	finder := (prefixSize = dictionarySize ifTrue: [ aBrotliDictionary firstVocabulary ]) ifNotNil: [ :vocabulary |
		          finder class onVocabulary: vocabulary ]
]

{ #category : 'matching' }
BrotliMatcher >> findFrom: start to: end [
	"Make the commands for these bytes, from `start` on and before `end`."

	self subclassResponsibility
]

{ #category : 'accessing' }
BrotliMatcher >> finder: aBrotliWordFinder [
	"Look for words of the dictionary too."

	finder := aBrotliWordFinder
]

{ #category : 'private' }
BrotliMatcher >> firstPlaceFor: position [
	"The first place that a copy to this position can reach."

	^ position - prefixSize > window
		  ifTrue: [ position - window ]
		  ifFalse: [ 0 ]
]

{ #category : 'initialization' }
BrotliMatcher >> initialize [

	super initialize.
	commands := BrotliCommands new.
	prefixSize := dictionarySize := forgotten := 0
]

{ #category : 'private' }
BrotliMatcher >> largestDistanceAt: position [
	"Distances after this one are for words of the dictionary."

	^ (position - prefixSize + forgotten min: window) + dictionarySize
]

{ #category : 'private' }
BrotliMatcher >> lengthAt: place and: position upTo: limit [
	"How many bytes a copy can give. It cannot go from the dictionary of the user into the data."

	^ self
		  sameAt: place
		  and: position
		  from: 0
		  upTo: ((place < prefixSize and: [ prefixSize - place < limit ])
				   ifTrue: [ prefixSize - place ]
				   ifFalse: [ limit ])
]

{ #category : 'private' }
BrotliMatcher >> move: places by: count [
	"Place 0 then also stands for all places before the buffer. That does no harm, because each place is compared."

	1 to: places size do: [ :index | places at: index put: ((places at: index) - count max: 0) ]
]

{ #category : 'matching' }
BrotliMatcher >> moveBy: count [
	"The buffer lost this many bytes at its beginning."

	forgotten := forgotten + count - prefixSize.
	prefixSize := 0.
	self move: table by: count
]

{ #category : 'accessing' }
BrotliMatcher >> period [
	"When the buffer forgets bytes, it must be a multiple of this number."

	^ period
]

{ #category : 'private' }
BrotliMatcher >> roomFor: count [
	"The size of a table with an item for each place that a copy can reach, when there are so many places."

	^ (1 bitShift: (count - 1) highBit) min: period
]

{ #category : 'private' }
BrotliMatcher >> sameAt: place and: position from: known upTo: limit [
	"How many bytes are the same at both places, at most `limit`. The first `known` of them are the same for sure."

	| length |
	length := known.
	[ length + 4 <= limit and: [ (buffer uint32AtOffset: place + length) = (buffer uint32AtOffset: position + length) ] ] whileTrue: [
		length := length + 4 ].
	[ length < limit and: [ (buffer at: place + length + 1) = (buffer at: position + length + 1) ] ] whileTrue: [
		length := length + 1 ].
	^ length
]

{ #category : 'private' }
BrotliMatcher >> setPeriod [

	period := 1 bitShift: (window + prefixSize - 1) highBit
]

{ #category : 'accessing' }
BrotliMatcher >> window: anInteger [

	window := anInteger.
	self setPeriod
]
