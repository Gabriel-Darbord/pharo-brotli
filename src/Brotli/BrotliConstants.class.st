"
I hold the tables that RFC 7932 fixes, for the reader and for the writer.

A command says how many literals to insert, and then how many bytes to copy. Its symbol gives both lengths as a first number and a width: read `width` more bits, and add them. `InsertBases`, `InsertWidths`, `CopyBases` and `CopyWidths` have these for the 704 symbols (section 5). `BlockBases` and `BlockWidths` do the same for the 26 symbols of a block length (section 6).

The context of a literal comes from the two bytes before it, in one of four modes (section 7.1). It is the entry of `LastByteContexts` for the last byte, together with the entry of `ByteBeforeContexts` for the byte before that one. Both are arrays with one table for each mode.
"
Class {
	#name : 'BrotliConstants',
	#superclass : 'SharedPool',
	#classVars : [
		'BlockBases',
		'BlockWidths',
		'ByteBeforeContexts',
		'CommandCells',
		'CopyBases',
		'CopyCodes',
		'CopyWidths',
		'InsertBases',
		'InsertCodes',
		'InsertWidths',
		'LastByteContexts'
	],
	#category : 'Brotli-Base',
	#package : 'Brotli',
	#tag : 'Base'
}

{ #category : 'class initialization' }
BrotliConstants class >> basesFrom: first widths: widths [
	"Each range begins where the one before it ends."

	| next |
	next := first.
	^ widths collect: [ :width |
			  | base |
			  base := next.
			  next := next + (1 bitShift: width).
			  base ]
]

{ #category : 'class initialization' }
BrotliConstants class >> codesBelow: count widths: widths [

	^ (ByteArray streamContents: [ :stream | widths withIndexDo: [ :width :index | stream next: (1 bitShift: width) put: index - 1 ] ])
		  first: count
]

{ #category : 'class initialization' }
BrotliConstants class >> initialize [

	self
		initializeCommands;
		initializeCommandCodes;
		initializeBlocks;
		initializeContexts
]

{ #category : 'class initialization' }
BrotliConstants class >> initializeBlocks [

	BlockWidths := #( 2 2 2 2 3 3 3 3 4 4 4 4 5 5 5 5 6 6 7 8 9 10 11 12 13 24 ).
	BlockBases := self basesFrom: 1 widths: BlockWidths
]

{ #category : 'class initialization' }
BrotliConstants class >> initializeCommandCodes [
	"The way back from lengths to symbols, for a writer. The codes for the lengths have a table: up to 6209 literals, and up to 2117 bytes of a copy. `CommandCells` has the first symbol of the cell for each upper part of an insert code and of a copy code."

	CommandCells := #( 128 192 384 256 320 512 448 576 640 ).
	InsertCodes := self codesBelow: 6210 widths: #( 0 0 0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 7 8 9 10 12 ).
	CopyCodes := #[ 0 0 ] , (self codesBelow: 2116 widths: #( 0 0 0 0 0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 7 8 9 10 ))
]

{ #category : 'class initialization' }
BrotliConstants class >> initializeCommands [
	"The upper part of a symbol chooses a cell with eight insert codes and eight copy codes. The first 128 symbols are for commands that use the last distance again."

	| insertWidths copyWidths insertBases copyBases |
	insertWidths := #( 0 0 0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 7 8 9 10 12 14 24 ).
	copyWidths := #( 0 0 0 0 0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 7 8 9 10 24 ).
	insertBases := self basesFrom: 0 widths: insertWidths.
	copyBases := self basesFrom: 2 widths: copyWidths.
	InsertBases := Array new: 704.
	InsertWidths := Array new: 704.
	CopyBases := Array new: 704.
	CopyWidths := Array new: 704.
	0 to: 703 do: [ :symbol |
			| cell insertCode copyCode |
			cell := #( #( 0 0 ) #( 0 8 ) #( 0 0 ) #( 0 8 ) #( 8 0 ) #( 8 8 ) #( 0 16 ) #( 16 0 ) #( 8 16 ) #( 16 8 ) #( 16 16 ) ) at:
				        symbol // 64 + 1.
			insertCode := cell first + (symbol // 8 \\ 8) + 1.
			copyCode := cell second + (symbol \\ 8) + 1.
			InsertBases at: symbol + 1 put: (insertBases at: insertCode).
			InsertWidths at: symbol + 1 put: (insertWidths at: insertCode).
			CopyBases at: symbol + 1 put: (copyBases at: copyCode).
			CopyWidths at: symbol + 1 put: (copyWidths at: copyCode) ]
]

{ #category : 'class initialization' }
BrotliConstants class >> initializeContexts [
	"The modes are: the low six bits of the last byte, its high six bits, text in UTF-8, and signed numbers."

	| signed |
	signed := self tableOf: [ :byte | #( 1 16 64 128 192 240 255 ) count: [ :first | first <= byte ] ].
	LastByteContexts := {
		                    (self tableOf: [ :byte | byte bitAnd: 63 ]).
		                    (self tableOf: [ :byte | byte bitShift: -2 ]).
		                    (self tableOf: [ :byte | self textContextOfLastByte: byte ]).
		                    (signed collect: [ :each | each bitShift: 3 ]) }.
	ByteBeforeContexts := {
		                      (ByteArray new: 256).
		                      (ByteArray new: 256).
		                      (self tableOf: [ :byte | self textContextOfByteBefore: byte ]).
		                      signed }
]

{ #category : 'class initialization' }
BrotliConstants class >> tableOf: aBlock [

	^ ((0 to: 255) collect: aBlock) asByteArray
]

{ #category : 'class initialization' }
BrotliConstants class >> textContextOfByteBefore: byte [

	| character |
	byte < 128 ifFalse: [
			^ byte < 224
				  ifTrue: [ 0 ]
				  ifFalse: [ 2 ] ].
	character := Character value: byte.
	character isLetter ifTrue: [
			^ character isUppercase
				  ifTrue: [ 2 ]
				  ifFalse: [ 3 ] ].
	character isDigit ifTrue: [ ^ 2 ].
	^ (byte > 32 and: [ byte < 127 ])
		  ifTrue: [ 1 ]
		  ifFalse: [ 0 ]
]

{ #category : 'class initialization' }
BrotliConstants class >> textContextOfLastByte: byte [
	"Four times the kind of the last character: 8 is a space, 48 a large vowel, 60 a small consonant, and so on. The bytes after ASCII only tell if the next byte goes on with the same character."

	byte < 128 ifTrue: [
			^ #[ 0 0 0 0 0 0 0 0 0 4 4 0 0 4 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 8 12 16 12 12 20 12 16 24 28 12 12 32 12 36 12 44 44 44 44
			     44 44 44 44 44 44 32 32 24 40 28 12 12 48 52 52 52 48 52 52 52 48 52 52 52 52 52 48 52 52 52 52 52 48 52 52 52 52 52 24 12
			     28 12 12 12 56 60 60 60 56 60 60 60 56 60 60 60 60 60 56 60 60 60 60 60 56 60 60 60 60 60 24 12 28 12 0 ] at: byte + 1 ].
	^ (byte bitAnd: 1) + (byte < 192
		   ifTrue: [ 0 ]
		   ifFalse: [ 2 ])
]
