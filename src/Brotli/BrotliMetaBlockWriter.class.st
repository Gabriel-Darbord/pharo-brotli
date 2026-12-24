"
I write the commands and the literals of one meta-block with prefix codes that are made for them (RFC 7932, section 9.2).

`write:of:from:to:isLast:` gets the commands, the buffer, and the part of it that the commands give.
"
Class {
	#name : 'BrotliMetaBlockWriter',
	#superclass : 'Object',
	#instVars : [
		'output',
		'buffer',
		'commands',
		'start',
		'commandSymbols',
		'distanceSymbols',
		'literalCode',
		'commandCode',
		'distanceCode'
	],
	#classVars : [
		'Cells',
		'CopyCodes',
		'InsertCodes'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'class initialization' }
BrotliMetaBlockWriter class >> codesBelow: count widths: widths [

	^ (ByteArray streamContents: [ :stream | widths withIndexDo: [ :width :index | stream next: (1 bitShift: width) put: index - 1 ] ])
		  first: count
]

{ #category : 'class initialization' }
BrotliMetaBlockWriter class >> initialize [
	"The codes for the lengths that have a table: up to 6209 literals and up to 2117 bytes of a copy. `Cells` has the first symbol of the cell for each upper part of an insert code and of a copy code."

	Cells := #( 128 192 384 256 320 512 448 576 640 ).
	InsertCodes := self codesBelow: 6210 widths: #( 0 0 0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 7 8 9 10 12 ).
	CopyCodes := #[ 0 0 ] , (self codesBelow: 2116 widths: #( 0 0 0 0 0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 7 8 9 10 ))
]

{ #category : 'instance creation' }
BrotliMetaBlockWriter class >> on: aBitWriter [

	^ self new setOutput: aBitWriter
]

{ #category : 'private' }
BrotliMetaBlockWriter >> computeCodes [

	| literalCounts commandCounts distanceCounts insertLengths advances position |
	literalCounts := Array new: 256 withAll: 0.
	commandCounts := Array new: 704 withAll: 0.
	distanceCounts := Array new: 64 withAll: 0.
	insertLengths := commands insertLengths.
	advances := commands advances.
	position := start.
	1 to: commands size do: [ :index |
			| symbol literalEnd |
			literalEnd := position + (insertLengths at: index).
			position + 1 to: literalEnd do: [ :place |
					| byte |
					byte := buffer at: place.
					literalCounts at: byte + 1 put: (literalCounts at: byte + 1) + 1 ].
			symbol := commandSymbols at: index.
			commandCounts at: symbol + 1 put: (commandCounts at: symbol + 1) + 1.
			(symbol > 127 and: [ (advances at: index) > 0 ]) ifTrue: [
					symbol := distanceSymbols at: index.
					distanceCounts at: symbol + 1 put: (distanceCounts at: symbol + 1) + 1 ].
			position := literalEnd + (advances at: index) ].
	literalCode := BrotliPrefixCode ofCounts: literalCounts.
	commandCode := BrotliPrefixCode ofCounts: commandCounts.
	distanceCode := BrotliPrefixCode ofCounts: distanceCounts
]

{ #category : 'private' }
BrotliMetaBlockWriter >> computeSymbols [

	| insertLengths copyLengths distanceCodes |
	commandSymbols := WordArray new: commands size.
	distanceSymbols := WordArray new: commands size.
	insertLengths := commands insertLengths.
	copyLengths := commands copyLengths.
	distanceCodes := commands distanceCodes.
	1 to: commands size do: [ :index |
			| code |
			code := distanceCodes at: index.
			commandSymbols
				at: index
				put: (self symbolFor: (insertLengths at: index) copy: (copyLengths at: index) isLastDistance: code = 0).
			distanceSymbols at: index put: (code < 16
					 ifTrue: [ code ]
					 ifFalse: [ self distanceSymbolFor: code ]) ]
]

{ #category : 'private' }
BrotliMetaBlockWriter >> distanceSymbolFor: code [
	"The symbols from 16 on are for ranges that get two times as long after each two (RFC 7932, section 4)."

	| offset width |
	offset := code - 12.
	width := offset highBit - 2.
	^ 16 + (width - 1 * 2) + ((offset bitShift: 0 - width) bitAnd: 1)
]

{ #category : 'initialization' }
BrotliMetaBlockWriter >> setOutput: aBitWriter [

	output := aBitWriter
]

{ #category : 'private' }
BrotliMetaBlockWriter >> symbolFor: insertLength copy: copyLength isLastDistance: isLastDistance [

	| insertCode copyCode low |
	insertCode := insertLength < 6210
		              ifTrue: [ InsertCodes at: insertLength + 1 ]
		              ifFalse: [
				              insertLength < 22594
					              ifTrue: [ 22 ]
					              ifFalse: [ 23 ] ].
	copyCode := copyLength < 2118
		            ifTrue: [ CopyCodes at: copyLength + 1 ]
		            ifFalse: [ 23 ].
	low := ((insertCode bitAnd: 7) bitShift: 3) + (copyCode bitAnd: 7).
	(isLastDistance and: [ insertCode < 8 and: [ copyCode < 16 ] ]) ifTrue: [ ^ (copyCode bitAnd: 8) * 8 + low ].
	^ (Cells at: (insertCode bitShift: -3) * 3 + (copyCode bitShift: -3) + 1) + low
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> write: someCommands of: aByteArray from: first to: last isLast: isLast [
	"The places in the buffer begin at 0. The byte at `last` is not in the meta-block."

	commands := someCommands.
	buffer := aByteArray.
	start := first.
	self
		computeSymbols;
		computeCodes;
		writeHeaderFor: last - first isLast: isLast isStored: false;
		writeCodes;
		writeCommands
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeCodes [
	"One type of blocks for each kind of symbols, and one prefix code for each: these are zeros."

	output write: 0 width: 3 + 6 + 2 + 2.
	literalCode writeOn: output.
	commandCode writeOn: output.
	distanceCode writeOn: output
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeCommands [

	| insertLengths copyLengths advances position |
	insertLengths := commands insertLengths.
	copyLengths := commands copyLengths.
	advances := commands advances.
	position := start.
	1 to: commands size do: [ :index |
			| symbol literalEnd |
			symbol := commandSymbols at: index.
			commandCode write: symbol on: output.
			output
				write: (insertLengths at: index) - (InsertBases at: symbol + 1) width: (InsertWidths at: symbol + 1);
				write: (copyLengths at: index) - (CopyBases at: symbol + 1) width: (CopyWidths at: symbol + 1).
			literalEnd := position + (insertLengths at: index).
			self writeLiteralsFrom: position to: literalEnd.
			(symbol > 127 and: [ (advances at: index) > 0 ]) ifTrue: [ self writeDistanceAt: index ].
			position := literalEnd + (advances at: index) ]
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeDistanceAt: index [

	| symbol width offset |
	symbol := distanceSymbols at: index.
	distanceCode write: symbol on: output.
	symbol < 16 ifTrue: [ ^ self ].
	offset := (commands distanceCodes at: index) - 12.
	width := (symbol - 16 bitShift: -1) + 1.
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
BrotliMetaBlockWriter >> writeLiteralsFrom: first to: last [

	| codes bits width |
	codes := literalCode codes.
	bits := width := 0.
	first + 1 to: last do: [ :place |
			| code |
			code := codes at: (buffer at: place) + 1.
			bits := bits + ((code bitShift: -4) bitShift: width).
			width := width + (code bitAnd: 15).
			width > 17 ifTrue: [
					output write: bits width: width.
					bits := width := 0 ] ].
	output write: bits width: width
]

{ #category : 'writing' }
BrotliMetaBlockWriter >> writeStored: aByteArray from: first to: last [
	"A meta-block without commands. It cannot be the last one."

	self writeHeaderFor: last - first isLast: false isStored: true.
	output
		fillByte;
		writeBytes: aByteArray from: first + 1 to: last
]
