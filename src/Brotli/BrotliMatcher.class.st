"
I find bytes that were there before, and make the commands that copy them. Each of my subclasses has another answer to the question how much time that is worth.

- `buffer`: the bytes to write, and those before them, as far as they are kept. My places in it begin at 0.
- `window`: how far back a copy can reach.
- `prefixSize`: how many bytes at the beginning of the buffer are a dictionary of the user.
- `commands`: what I found.
- `table`: for the hash of some bytes, a place where they were.
"
Class {
	#name : 'BrotliMatcher',
	#superclass : 'Object',
	#instVars : [
		'buffer',
		'window',
		'prefixSize',
		'commands',
		'table'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliMatcher >> buffer: aByteArray [

	buffer := aByteArray
]

{ #category : 'accessing' }
BrotliMatcher >> commands [

	^ commands
]

{ #category : 'matching' }
BrotliMatcher >> findFrom: start to: end [
	"Make the commands for these bytes, from `start` on and before `end`."

	self subclassResponsibility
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
	prefixSize := 0
]

{ #category : 'private' }
BrotliMatcher >> lengthAt: place and: position to: end [
	"How many bytes are the same at both places. The first four are known to be. A copy cannot go from the dictionary of the user into the data."

	| last length |
	last := place < prefixSize
		        ifTrue: [ end - position min: prefixSize - place ]
		        ifFalse: [ end - position ].
	length := 4.
	[ length + 4 <= last and: [ (buffer uint32AtOffset: place + length) = (buffer uint32AtOffset: position + length) ] ] whileTrue: [
		length := length + 4 ].
	[ length < last and: [ (buffer at: place + length + 1) = (buffer at: position + length + 1) ] ] whileTrue: [
		length := length + 1 ].
	^ length min: last
]

{ #category : 'private' }
BrotliMatcher >> move: places by: count [
	"Place 0 then also stands for all places before the buffer. That does no harm, because each place is compared."

	1 to: places size do: [ :index | places at: index put: ((places at: index) - count max: 0) ]
]

{ #category : 'matching' }
BrotliMatcher >> moveBy: count [
	"The buffer lost this many bytes at its beginning."

	prefixSize := 0.
	self move: table by: count
]

{ #category : 'accessing' }
BrotliMatcher >> window: anInteger [

	window := anInteger
]
