"
I change a word of a dictionary before it goes into the result (RFC 7932, section 8). I do something to the word, and then I put a prefix before it and a suffix after it.

	(BrotliTransform prefix: ' ' operation: 10 suffix: ', ') valueFor: 'time' asByteArray. ""the bytes of ' Time, '""

The operations are numbers, as in RFC 9841, section 3.1.2:

- 0: nothing. 1 to 9: leave out so many bytes at the end. 12 to 20: leave out 1 to 9 bytes at the beginning.
- 10: make the first character a capital. 11: make all characters capitals. This is exact only for ASCII. For other characters it changes one bit of UTF-8, and the format fixes that.
- 21 and 22: add `parameter` to the first character, or to all of them. Only a dictionary of the user has these.
"
Class {
	#name : 'BrotliTransform',
	#superclass : 'Object',
	#instVars : [
		'prefix',
		'operation',
		'suffix',
		'parameter'
	],
	#category : 'Brotli-Dictionary',
	#package : 'Brotli',
	#tag : 'Dictionary'
}

{ #category : 'instance creation' }
BrotliTransform class >> builtIn [
	"Answer the 121 transformations that every reader knows, in the order of their numbers."

	| affixes rows |
	affixes := self builtInAffixes.
	rows := self builtInRows.
	^ (1 to: rows size by: 3) collect: [ :index |
		  self prefix: (affixes at: (rows at: index) + 1) operation: (rows at: index + 1) suffix: (affixes at: (rows at: index + 2) + 1) ]
]

{ #category : 'private - data' }
BrotliTransform class >> builtInAffixes [

	^ #( ' ' ', ' ' of the ' ' of ' 's ' '.' ' and ' ' in ' '"' ' to ' '">' ) , { String lf } , #( '. ' ']' ' for ' ' a ' ' that ' )
	  , #( '''' ' with ' ' from ' ' by ' '(' '. The ' ' on ' ' as ' ' is ' 'ing ' ) , { (String lf , String tab) }
	  , #( ':' 'ed ' '="' ' at ' 'ly ' ',' '=''' '.com/' '. This ' ' not ' 'er ' 'al ' 'ful ' 'ive ' 'less ' 'est ' 'ize ' )
	  , { #[ 194 160 ] } , #( 'ous ' ' the ' 'e ' '' ) collect: [ :each | each asByteArray ]
]

{ #category : 'private - data' }
BrotliTransform class >> builtInRows [
	"Three numbers for each transformation: the prefix, the operation and the suffix (RFC 7932, appendix B). Prefixes and suffixes are places in builtInAffixes, from 0 on."

	^ #[
		49 0 49 49 0 0 0 0 0 49 12 49 49 10 0 49 0 47 0 0 49 4 0 0 49 0 3 49 10 49
		49 0 6 49 13 49 49 1 49 1 0 0 49 0 1 0 10 0 49 0 7 49 0 9 48 0 0 49 0 8
		49 0 5 49 0 10 49 0 11 49 3 49 49 0 13 49 0 14 49 14 49 49 2 49 49 0 15 49 0 16
		0 10 49 49 0 12 5 0 49 0 0 1 49 15 49 49 0 18 49 0 17 49 0 19 49 0 20 49 16 49
		49 17 49 47 0 49 49 4 49 49 0 22 49 11 49 49 0 23 49 0 24 49 0 25 49 7 49 49 1 26
		49 0 27 49 0 28 0 0 12 49 0 29 49 20 49 49 18 49 49 6 49 49 0 21 49 10 1 49 8 49
		49 0 31 49 0 32 47 0 3 49 5 49 49 9 49 0 10 1 49 10 8 5 0 21 49 11 0 49 10 10
		49 0 30 0 0 5 35 0 49 47 0 2 49 10 17 49 0 36 49 0 33 5 0 0 49 10 21 49 10 5
		49 0 37 0 0 30 49 0 38 0 11 0 49 0 39 0 11 49 49 0 34 49 11 8 49 10 12 0 0 21
		49 0 40 0 10 12 49 0 41 49 0 42 49 11 17 49 0 43 0 10 5 49 11 10 0 0 34 49 10 33
		49 0 44 49 11 5 45 0 49 0 0 33 49 10 30 49 11 30 49 0 46 49 11 1 49 10 34 0 10 33
		0 11 30 0 11 1 49 11 33 49 11 21 49 11 12 0 11 5 49 11 34 0 11 12 0 10 30 0 11 34
		0 10 34 ]
]

{ #category : 'instance creation' }
BrotliTransform class >> prefix: aByteArray operation: anInteger suffix: anotherByteArray [

	^ self
		  prefix: aByteArray
		  operation: anInteger
		  suffix: anotherByteArray
		  parameter: 0
]

{ #category : 'instance creation' }
BrotliTransform class >> prefix: aByteArray operation: anInteger suffix: anotherByteArray parameter: aNumber [

	^ self new
		  setPrefix: aByteArray asByteArray
		  operation: anInteger
		  suffix: anotherByteArray asByteArray
		  parameter: aNumber
]

{ #category : 'private' }
BrotliTransform >> capitalize: bytes at: place to: last [
	"Answer how many bytes the character has. The word can end in the middle of a character."

	| byte |
	byte := bytes at: place.
	byte < 192 ifTrue: [
			(byte between: 97 and: 122) ifTrue: [ bytes at: place put: byte - 32 ].
			^ 1 ].
	byte < 224 ifTrue: [
			place < last ifTrue: [ bytes at: place + 1 put: ((bytes at: place + 1) bitXor: 32) ].
			^ 2 ].
	place + 1 < last ifTrue: [ bytes at: place + 2 put: ((bytes at: place + 2) bitXor: 5) ].
	^ 3
]

{ #category : 'private' }
BrotliTransform >> change: bytes from: first to: last [
	"Change the first character, or all of them."

	| place |
	(#( 10 11 21 22 ) includes: operation) ifFalse: [ ^ self ].
	place := first.
	[ place <= last ] whileTrue: [
			place := place + (operation < 12
				          ifTrue: [ self capitalize: bytes at: place to: last ]
				          ifFalse: [ self shift: bytes at: place to: last ]).
			operation \\ 11 = 10 ifTrue: [ ^ self ] ]
]

{ #category : 'private' }
BrotliTransform >> omittedAtBeginning [

	^ (operation between: 12 and: 20)
		  ifTrue: [ operation - 11 ]
		  ifFalse: [ 0 ]
]

{ #category : 'private' }
BrotliTransform >> omittedCount [

	operation <= 9 ifTrue: [ ^ operation ].
	^ self omittedAtBeginning
]

{ #category : 'accessing' }
BrotliTransform >> operation [

	^ operation
]

{ #category : 'accessing' }
BrotliTransform >> parameter [

	^ parameter
]

{ #category : 'accessing' }
BrotliTransform >> prefix [

	^ prefix
]

{ #category : 'transforming' }
BrotliTransform >> put: bytes from: start length: length into: target after: position [
	"Write what a word becomes. The word has so many bytes, from `start` on. Answer the position of the last byte written."

	| first last end |
	first := position + prefix size.
	last := first + (length - self omittedCount max: 0).
	end := last + suffix size.
	target
		replaceFrom: position + 1
		to: first
		with: prefix
		startingAt: 1.
	target
		replaceFrom: first + 1
		to: last
		with: bytes
		startingAt: start + self omittedAtBeginning.
	target
		replaceFrom: last + 1
		to: end
		with: suffix
		startingAt: 1.
	self change: target from: first + 1 to: last.
	^ end
]

{ #category : 'initialization' }
BrotliTransform >> setPrefix: aByteArray operation: anInteger suffix: anotherByteArray parameter: aNumber [

	prefix := aByteArray.
	operation := anInteger.
	suffix := anotherByteArray.
	parameter := aNumber
]

{ #category : 'private' }
BrotliTransform >> shift: bytes at: place to: last [
	"Add the parameter to one character, and answer how many bytes it has (RFC 9841, section 3.1.2)."

	| byte size leading code |
	byte := bytes at: place.
	(byte between: 128 and: 191) | (byte >= 248) ifTrue: [ ^ 1 ].
	size := byte < 128
		        ifTrue: [ 1 ]
		        ifFalse: [
				        byte < 224
					        ifTrue: [ 2 ]
					        ifFalse: [
							        byte < 240
								        ifTrue: [ 3 ]
								        ifFalse: [ 4 ] ] ].
	place + size - 1 > last ifTrue: [ ^ last - place + 1 ].
	leading := #( 127 31 15 7 ) at: size.
	code := byte bitAnd: leading.
	place + 1 to: place + size - 1 do: [ :each | code := (code bitShift: 6) + ((bytes at: each) bitAnd: 63) ].
	code := code + (parameter < 32768
		         ifTrue: [ parameter ]
		         ifFalse: [ parameter - 65536 ]).
	place + size - 1 to: place + 1 by: -1 do: [ :each |
			bytes at: each put: ((bytes at: each) bitAnd: 192) + (code bitAnd: 63).
			code := code bitShift: -6 ].
	bytes at: place put: byte - (byte bitAnd: leading) + (code bitAnd: leading).
	^ size
]

{ #category : 'accessing' }
BrotliTransform >> suffix [

	^ suffix
]

{ #category : 'transforming' }
BrotliTransform >> valueFor: aWord [
	"Answer the bytes that this word becomes."

	| result |
	result := ByteArray new: prefix size + aWord size + suffix size.
	^ result copyFrom: 1 to: (self
			   put: aWord
			   from: 1
			   length: aWord size
			   into: result
			   after: 0)
]
