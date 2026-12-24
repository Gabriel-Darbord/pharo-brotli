"
I write a context map: for each context, the number of its prefix code (RFC 7932, section 7.3).

A number is written as its place in the list of all numbers, where the last one used is always at the beginning. Then a number that is there again and again gives zeros. A run of 2^n zeros or more, but less than 2^(n + 1), has the token `n` with `n` bits for the rest.
"
Class {
	#name : 'BrotliContextMapWriter',
	#superclass : 'Object',
	#instVars : [
		'output',
		'map',
		'tokens',
		'longestRun'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
BrotliContextMapWriter class >> on: aBitWriter [

	^ self new setOutput: aBitWriter
]

{ #category : 'private' }
BrotliContextMapWriter >> addRun: count [

	| left |
	left := count.
	[ left > 0 ] whileTrue: [
			| width |
			width := left highBit - 1 min: 6.
			tokens add: width -> (left - (1 bitShift: width) min: (1 bitShift: width) - 1).
			left := left - (1 bitShift: width) - tokens last value.
			longestRun := longestRun max: width ]
]

{ #category : 'private' }
BrotliContextMapWriter >> makeTokens [
	"A token is an association with the value of its extra bits. Longer runs than 63 are cut, so that their tokens do not need much room."

	| index |
	tokens := OrderedCollection new.
	longestRun := 0.
	index := 1.
	[ index <= map size ] whileTrue: [
			(map at: index) = 0
				ifTrue: [
						| first |
						first := index.
						[ index <= map size and: [ (map at: index) = 0 ] ] whileTrue: [ index := index + 1 ].
						self addRun: index - first ]
				ifFalse: [
						tokens add: 0 - (map at: index) -> 0.
						index := index + 1 ] ].
	"The tokens for runs come before the others."
	tokens do: [ :each | each key < 0 ifTrue: [ each key: longestRun - each key ] ]
]

{ #category : 'private' }
BrotliContextMapWriter >> placesOf: numbers [

	| list |
	list := (0 to: 255) asOrderedCollection.
	^ numbers collect: [ :number |
			  | place |
			  place := list indexOf: number.
			  place > 1 ifTrue: [
					  list removeAt: place.
					  list addFirst: number ].
			  place - 1 ]
]

{ #category : 'initialization' }
BrotliContextMapWriter >> setOutput: aBitWriter [

	output := aBitWriter
]

{ #category : 'writing' }
BrotliContextMapWriter >> write: numbers codeCount: codeCount [
	"The numbers begin at 0. There are at least two codes."

	| counts code |
	map := self placesOf: numbers.
	self makeTokens.
	counts := Array new: codeCount + longestRun withAll: 0.
	tokens do: [ :each | counts at: each key + 1 put: (counts at: each key + 1) + 1 ].
	code := BrotliPrefixCode ofCounts: counts.
	longestRun = 0
		ifTrue: [ output write: 0 width: 1 ]
		ifFalse: [
				output
					write: 1 width: 1;
					write: longestRun - 1 width: 4 ].
	code writeOn: output.
	tokens do: [ :each |
			code write: each key on: output.
			each key <= longestRun ifTrue: [ output write: each value width: each key ] ].
	"The numbers are places in a list."
	output write: 1 width: 1
]
