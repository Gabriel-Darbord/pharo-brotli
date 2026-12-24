"
I am the list of commands of one meta-block. A command inserts some literals, and then copies bytes that were there before.

	commands := BrotliCommands new.
	commands insert: 3 copy: 5 distance: 3.
	commands insert: 0 copy: 4 distance: 3.
	commands distanceCodes first: 2. ""#[ 18 0 ]""

Each command has an item in these arrays:
- `insertLengths`: how many literals.
- `copyLengths`: the length of the copy as it is written.
- `advances`: how many bytes the copy gives. It is another number than the length only for words of the dictionary. It is 0 in the last command when nothing is copied.
- `distanceCodes`: a code from 0 to 15 for a distance near one of the last four, else the distance plus 15 (RFC 7932, section 4).

I keep the last four distances, because they go on from one meta-block to the next. `forgetCommands` goes back to those before the meta-block, when it is written without commands.
"
Class {
	#name : 'BrotliCommands',
	#superclass : 'Object',
	#instVars : [
		'size',
		'insertLengths',
		'copyLengths',
		'advances',
		'distanceCodes',
		'last',
		'second',
		'third',
		'fourth',
		'saved'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'symbols' }
BrotliCommands class >> copyCodeOf: length [

	^ length < 2118
		  ifTrue: [ CopyCodes at: length + 1 ]
		  ifFalse: [ 23 ]
]

{ #category : 'symbols' }
BrotliCommands class >> distanceSymbolOf: code [
	"The symbols from 16 on are for ranges that get two times as long after each two (RFC 7932, section 4)."

	| offset width |
	code < 16 ifTrue: [ ^ code ].
	offset := code - 12.
	width := offset highBit - 2.
	^ 14 + (width * 2) + ((offset bitShift: 0 - width) bitAnd: 1)
]

{ #category : 'symbols' }
BrotliCommands class >> insertCodeOf: length [

	length < 6210 ifTrue: [ ^ InsertCodes at: length + 1 ].
	^ length < 22594
		  ifTrue: [ 22 ]
		  ifFalse: [ 23 ]
]

{ #category : 'symbols' }
BrotliCommands class >> symbolForInsertCode: insertCode copyCode: copyCode isLastDistance: isLastDistance [
	"The symbols below 128 say that the distance is the last one again. They are there only for short lengths (RFC 7932, section 5)."

	| low |
	low := ((insertCode bitAnd: 7) bitShift: 3) + (copyCode bitAnd: 7).
	(isLastDistance and: [ insertCode < 8 and: [ copyCode < 16 ] ]) ifTrue: [ ^ (copyCode bitAnd: 8) * 8 + low ].
	^ (CommandCells at: (insertCode bitShift: -3) * 3 + (copyCode bitShift: -3) + 1) + low
]

{ #category : 'accessing' }
BrotliCommands >> advances [

	^ advances
]

{ #category : 'adding' }
BrotliCommands >> begin [
	"Begin the next meta-block."

	size := 0.
	saved := {
		         last.
		         second.
		         third.
		         fourth }
]

{ #category : 'accessing' }
BrotliCommands >> codeOf: distance [
	"The codes from 4 on are for the last distance minus 1, plus 1, minus 2, plus 2, minus 3 and plus 3, and then the same for the one before it."

	| difference |
	distance = last ifTrue: [ ^ 0 ].
	distance = second ifTrue: [ ^ 1 ].
	distance = third ifTrue: [ ^ 2 ].
	distance = fourth ifTrue: [ ^ 3 ].
	difference := distance - last.
	(difference < 4 and: [ difference > -4 ]) ifTrue: [ ^ #( 8 6 4 0 5 7 9 ) at: difference + 4 ].
	difference := distance - second.
	(difference < 4 and: [ difference > -4 ]) ifTrue: [ ^ #( 14 12 10 0 11 13 15 ) at: difference + 4 ].
	^ distance + 15
]

{ #category : 'accessing' }
BrotliCommands >> copyLengths [

	^ copyLengths
]

{ #category : 'accessing' }
BrotliCommands >> distanceCodes [

	^ distanceCodes
]

{ #category : 'symbols' }
BrotliCommands >> distanceSymbolAt: index [
	"Nil if the command has no distance, because the meta-block ends or because its symbol says that it is the last one again."

	(advances at: index) = 0 ifTrue: [ ^ nil ].
	((distanceCodes at: index) = 0 and: [ (self symbolAt: index) < 128 ]) ifTrue: [ ^ nil ].
	^ self class distanceSymbolOf: (distanceCodes at: index)
]

{ #category : 'adding' }
BrotliCommands >> forgetCommands [
	"The meta-block has no commands after all, so the distances are those from before."

	last := saved at: 1.
	second := saved at: 2.
	third := saved at: 3.
	fourth := saved at: 4.
	size := 0
]

{ #category : 'accessing' }
BrotliCommands >> fourth [

	^ fourth
]

{ #category : 'initialization' }
BrotliCommands >> initialize [

	super initialize.
	last := 4.
	second := 11.
	third := 15.
	fourth := 16.
	self makeRoomFor: 1024.
	self begin
]

{ #category : 'adding' }
BrotliCommands >> insert: literalCount [
	"The last command of a meta-block, when literals are left."

	self
		insert: literalCount
		copy: 4
		advance: 0
		code: 0
]

{ #category : 'private' }
BrotliCommands >> insert: literalCount copy: length advance: count code: code [

	size = insertLengths size ifTrue: [ self makeRoomFor: size * 2 ].
	size := size + 1.
	insertLengths at: size put: literalCount.
	copyLengths at: size put: length.
	advances at: size put: count.
	distanceCodes at: size put: code
]

{ #category : 'adding' }
BrotliCommands >> insert: literalCount copy: length distance: distance [

	| code |
	code := self codeOf: distance.
	code = 0 ifFalse: [
			fourth := third.
			third := second.
			second := last.
			last := distance ].
	self
		insert: literalCount
		copy: length
		advance: length
		code: code
]

{ #category : 'adding' }
BrotliCommands >> insert: literalCount word: length advance: count distance: distance [
	"A word of the dictionary. Its distance is not one of the last four afterwards."

	self
		insert: literalCount
		copy: length
		advance: count
		code: distance + 15
]

{ #category : 'accessing' }
BrotliCommands >> insertLengths [

	^ insertLengths
]

{ #category : 'accessing' }
BrotliCommands >> last [
	"The last distance."

	^ last
]

{ #category : 'private' }
BrotliCommands >> makeRoomFor: count [

	| larger |
	larger := [ :array |
		          (WordArray new: count)
			          replaceFrom: 1
			          to: (array ifNil: [ 0 ] ifNotNil: [ size ])
			          with: (array ifNil: [ #(  ) ])
			          startingAt: 1;
			          yourself ].
	insertLengths := larger value: insertLengths.
	copyLengths := larger value: copyLengths.
	advances := larger value: advances.
	distanceCodes := larger value: distanceCodes
]

{ #category : 'accessing' }
BrotliCommands >> second [

	^ second
]

{ #category : 'accessing' }
BrotliCommands >> size [

	^ size
]

{ #category : 'symbols' }
BrotliCommands >> symbolAt: index [

	^ self class
		  symbolForInsertCode: (self class insertCodeOf: (insertLengths at: index))
		  copyCode: (self class copyCodeOf: (copyLengths at: index))
		  isLastDistance: (distanceCodes at: index) = 0
]

{ #category : 'accessing' }
BrotliCommands >> third [

	^ third
]
