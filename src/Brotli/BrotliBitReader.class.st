"
I read numbers, symbols and prefix codes from compressed bytes, bit by bit.

	reader := BrotliBitReader onBytes: #[ 2r10110 ].
	reader readBits: 1. ""0""
	reader readBits: 2. ""2r11""

The bytes are in `buffer`, from `index` to `limit`. The next bits are in `bits`, lowest first, and there are `bitCount` of them. More bytes come from the stream `source`. Without a source, the buffer is everything.

I ask the source for more only when the next number or symbol needs it. So an answer that a server sends in parts can be read part by part.

The table of a prefix code is described in `BrotliTableBuilder`.
"
Class {
	#name : 'BrotliBitReader',
	#superclass : 'Object',
	#instVars : [
		'source',
		'buffer',
		'index',
		'limit',
		'base',
		'bits',
		'bitCount'
	],
	#classVars : [
		'CodeLengthOrder',
		'CodeLengthTable'
	],
	#category : 'Brotli-Reading',
	#package : 'Brotli',
	#tag : 'Reading'
}

{ #category : 'class initialization' }
BrotliBitReader class >> initialize [

	CodeLengthOrder := #( 1 2 3 4 0 5 17 6 16 7 8 9 10 11 12 13 14 15 ).
	CodeLengthTable := BrotliTableBuilder tableOf: #( 0 3 4 2 1 5 ) counts: #( 0 3 1 2 0 0 0 0 0 0 0 0 0 0 0 )
]

{ #category : 'instance creation' }
BrotliBitReader class >> on: aBinaryStream [

	^ self on: aBinaryStream pieceSize: 65536
]

{ #category : 'instance creation' }
BrotliBitReader class >> on: aBinaryStream pieceSize: anInteger [
	"Answer a reader that asks the stream for so many bytes at a time. With a piece size of 1, it never takes a byte that it does not need."

	^ self new setStream: aBinaryStream pieceSize: anInteger
]

{ #category : 'instance creation' }
BrotliBitReader class >> onBytes: aByteArray [
	"Answer a reader of these bytes, and of nothing after them."

	^ self new setBytes: aByteArray
]

{ #category : 'accessing' }
BrotliBitReader >> bitPosition [
	"The number of bits read so far."

	^ (base + index) * 8 - bitCount
]

{ #category : 'private' }
BrotliBitReader >> entryAt: negativeEntry in: table [
	"Answer the entry for a code of more than nine bits."

	| part |
	part := 0 - negativeEntry.
	^ table at: (part bitShift: -4) + ((bits bitShift: -9) bitAnd: (1 bitShift: (part bitAnd: 15)) - 1)
]

{ #category : 'filling' }
BrotliBitReader >> fillBuffer [
	"Get the next piece from the source. Keep the last eight bytes, because some of them can still be in `bits`, and unfillBytes gives them back."

	| kept count |
	kept := limit min: 8.
	count := source ifNil: [ 0 ] ifNotNil: [
			         buffer
				         replaceFrom: 1
				         to: kept
				         with: buffer
				         startingAt: limit - kept + 1.
			         source readInto: buffer startingAt: kept + 1 count: buffer size - 8 ].
	count = 0 ifTrue: [ BrotliTruncatedError signal: 'The data ends too early' atBit: self bitPosition ].
	base := base + limit - kept.
	index := kept.
	limit := kept + count
]

{ #category : 'filling' }
BrotliBitReader >> fillByte [

	index < limit ifFalse: [ self fillBuffer ].
	index := index + 1.
	bits := bits + ((buffer at: index) bitShift: bitCount).
	bitCount := bitCount + 8
]

{ #category : 'filling' }
BrotliBitReader >> fillForSymbol: table [
	"Get enough bits for the next symbol of this code, and do not wait for a byte that it does not need."

	index + 4 <= limit ifTrue: [ ^ self fillWord ].
	[
		| entry |
		entry := table at: (bits bitAnd: 511) + 1.
		entry < 0 ifTrue: [
				entry := bitCount > 9
					         ifTrue: [ self entryAt: entry in: table ]
					         ifFalse: [ 15 ] ].
		bitCount < (entry bitAnd: 15) ] whileTrue: [ self fillByte ]
]

{ #category : 'filling' }
BrotliBitReader >> fillTo: width [
	"Get at least so many bits, and take four bytes at once if they are there."

	index + 4 <= limit ifTrue: [ ^ self fillWord ].
	[ bitCount < width ] whileTrue: [ self fillByte ]
]

{ #category : 'filling' }
BrotliBitReader >> fillWord [

	bits := bits + ((buffer uint32AtOffset: index) bitShift: bitCount).
	index := index + 4.
	bitCount := bitCount + 32
]

{ #category : 'initialization' }
BrotliBitReader >> initialize [

	super initialize.
	index := 0.
	base := 0.
	limit := 0.
	bits := 0.
	bitCount := 0
]

{ #category : 'reading' }
BrotliBitReader >> readBits: width [
	"Read a number of so many bits, at most 32."

	| value |
	bitCount < width ifTrue: [ self fillTo: width ].
	value := bits bitAnd: (1 bitShift: width) - 1.
	bits := bits bitShift: 0 - width.
	bitCount := bitCount - width.
	^ value
]

{ #category : 'reading' }
BrotliBitReader >> readCount [
	"Read a number from 1 to 256 (RFC 7932, section 9.2)."

	| width |
	(self readBits: 1) = 0 ifTrue: [ ^ 1 ].
	width := self readBits: 3.
	^ (1 bitShift: width) + (self readBits: width) + 1
]

{ #category : 'prefix codes' }
BrotliBitReader >> readLengthCodeSkipping: skipped upTo: symbolLimit [
	"The lengths of the codes are written with a small prefix code of their own. Read that one first."

	| lengths space place count |
	lengths := ByteArray new: 18.
	space := 32.
	count := 0.
	place := skipped + 1.
	[ space > 0 and: [ place <= 18 ] ] whileTrue: [
			| length |
			length := self readSymbol: CodeLengthTable.
			length = 0 ifFalse: [
					lengths at: (CodeLengthOrder at: place) + 1 put: length.
					count := count + 1.
					space := space - (32 bitShift: 0 - length) ].
			place := place + 1 ].
	(space = 0 or: [ count = 1 ]) ifFalse: [ self signalError: 'The prefix code for code lengths is not complete' ].
	^ self readLengthsWith: (BrotliTableBuilder tableOfLengths: lengths) upTo: symbolLimit
]

{ #category : 'prefix codes' }
BrotliBitReader >> readLengthsWith: table upTo: symbolLimit [
	"Read a code length for each symbol, until the code is complete. 16 repeats the length before it, and 17 repeats zero. One repeat directly after the other makes the first one longer (RFC 7932, section 3.5)."

	| lengths symbol space previous repeated repeat |
	lengths := ByteArray new: symbolLimit.
	symbol := 0.
	space := 32768.
	previous := 8.
	repeated := 0.
	repeat := 0.
	[ space > 0 and: [ symbol < symbolLimit ] ] whileTrue: [
			| length |
			length := self readSymbol: table.
			length < 16
				ifTrue: [
						repeat := 0.
						symbol := symbol + 1.
						length = 0 ifFalse: [
								lengths at: symbol put: length.
								previous := length.
								space := space - (32768 bitShift: 0 - length) ] ]
				ifFalse: [
						| width value added |
						width := length - 14.
						value := length = 16
							         ifTrue: [ previous ]
							         ifFalse: [ 0 ].
						value = repeated ifFalse: [
								repeated := value.
								repeat := 0 ].
						added := repeat.
						repeat > 0 ifTrue: [ repeat := repeat - 2 bitShift: width ].
						repeat := repeat + (self readBits: width) + 3.
						added := repeat - added.
						symbol + added > symbolLimit ifTrue: [ self signalError: 'A prefix code has more lengths than symbols' ].
						value = 0 ifFalse: [
								symbol + 1 to: symbol + added do: [ :each | lengths at: each put: value ].
								space := space - (added * (32768 bitShift: 0 - value)) ].
						symbol := symbol + added ] ].
	space = 0 ifFalse: [ self signalError: 'A prefix code is not complete' ].
	^ BrotliTableBuilder tableOfLengths: lengths
]

{ #category : 'prefix codes' }
BrotliBitReader >> readPrefixCodeOf: alphabetSize [
	"Read the description of a prefix code (RFC 7932, sections 3.4 and 3.5), and answer its table."

	^ self readPrefixCodeOf: alphabetSize upTo: alphabetSize
]

{ #category : 'prefix codes' }
BrotliBitReader >> readPrefixCodeOf: alphabetSize upTo: symbolLimit [
	"The alphabet can have symbols that no reader understands. They begin at `symbolLimit`, and must not be there."

	| kind |
	kind := self readBits: 2.
	^ kind = 1
		  ifTrue: [ self readSimpleCodeOf: alphabetSize upTo: symbolLimit ]
		  ifFalse: [ self readLengthCodeSkipping: kind upTo: symbolLimit ]
]

{ #category : 'prefix codes' }
BrotliBitReader >> readSimpleCodeOf: alphabetSize upTo: symbolLimit [
	"One to four symbols, one after the other."

	| symbols width counts |
	width := (alphabetSize - 1) highBit.
	symbols := Array new: (self readBits: 2) + 1.
	1 to: symbols size do: [ :place |
			| symbol |
			symbol := self readBits: width.
			symbol < symbolLimit ifFalse: [ self signalError: 'A prefix code has a symbol that does not exist' ].
			(symbols indexOf: symbol) = 0 ifFalse: [ self signalError: 'A prefix code has the same symbol twice' ].
			symbols at: place put: symbol ].
	counts := Array new: 15 withAll: 0.
	(symbols size = 4 and: [ (self readBits: 1) = 1 ])
		ifTrue: [
				counts
					replaceFrom: 1
					to: 3
					with: #( 1 1 2 )
					startingAt: 1.
				self sort: symbols from: 3 to: 4 ]
		ifFalse: [
				counts
					replaceFrom: 1
					to: 2
					with: (#( #( 0 0 ) #( 2 0 ) #( 1 2 ) #( 0 4 ) ) at: symbols size)
					startingAt: 1.
				self
					sort: symbols
					from: (symbols size = 3
							 ifTrue: [ 2 ]
							 ifFalse: [ 1 ])
					to: symbols size ].
	^ BrotliTableBuilder tableOf: symbols counts: counts
]

{ #category : 'reading' }
BrotliBitReader >> readSymbol: table [
	"Read the next symbol of the code with this table. See BrotliTableBuilder."

	| entry length |
	bitCount < 15 ifTrue: [ self fillForSymbol: table ].
	entry := table at: (bits bitAnd: 511) + 1.
	entry < 0 ifTrue: [ entry := self entryAt: entry in: table ].
	length := entry bitAnd: 15.
	bits := bits bitShift: 0 - length.
	bitCount := bitCount - length.
	^ entry bitShift: -4
]

{ #category : 'initialization' }
BrotliBitReader >> setBytes: aByteArray [

	buffer := aByteArray.
	limit := aByteArray size
]

{ #category : 'initialization' }
BrotliBitReader >> setStream: aBinaryStream pieceSize: anInteger [

	source := aBinaryStream.
	buffer := ByteArray new: anInteger + 8
]

{ #category : 'errors' }
BrotliBitReader >> signalError: aString [

	^ BrotliError signal: aString atBit: self bitPosition
]

{ #category : 'reading' }
BrotliBitReader >> skipPadding [
	"Go to the next whole byte. The bits before it must be zero."

	(self readBits: (bitCount bitAnd: 7)) = 0 ifFalse: [ self signalError: 'The bits that fill the last byte are not zero' ]
]

{ #category : 'prefix codes' }
BrotliBitReader >> sort: symbols from: first to: last [
	"Symbols whose codes have the same length are in increasing order."

	symbols
		replaceFrom: first
		to: last
		with: (symbols copyFrom: first to: last) sort
		startingAt: 1
]

{ #category : 'filling' }
BrotliBitReader >> unfillBytes [
	"Give the whole bytes in `bits` back to the buffer. Only after skipPadding."

	index := index - (bitCount bitShift: -3).
	bits := 0.
	bitCount := 0
]
