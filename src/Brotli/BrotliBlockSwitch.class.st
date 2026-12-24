"
A meta-block has three kinds of symbols: literals, commands and distances. Each kind is divided into blocks, and each block has a type. I know the type of the current block of one kind, and I read what the next one is (RFC 7932, section 6).

`count` is the number of types. With a single type there is only one block, and nothing to read.
"
Class {
	#name : 'BrotliBlockSwitch',
	#superclass : 'Object',
	#instVars : [
		'count',
		'typeTable',
		'lengthTable',
		'type',
		'previousType'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Reading',
	#package : 'Brotli',
	#tag : 'Reading'
}

{ #category : 'accessing' }
BrotliBlockSwitch >> count [

	^ count
]

{ #category : 'initialization' }
BrotliBlockSwitch >> initialize [

	super initialize.
	count := 1.
	type := 0.
	previousType := 1
]

{ #category : 'reading' }
BrotliBlockSwitch >> readFrom: aReader [
	"Read how many types there are and the codes for the switches. Answer the length of the first block."

	count := aReader readCount.
	count = 1 ifTrue: [ ^ 1 bitShift: 24 ].
	typeTable := aReader readPrefixCodeOf: count + 2.
	lengthTable := aReader readPrefixCodeOf: 26.
	^ self readLengthFrom: aReader
]

{ #category : 'private' }
BrotliBlockSwitch >> readLengthFrom: aReader [

	| symbol |
	symbol := aReader readSymbol: lengthTable.
	^ (BlockBases at: symbol + 1) + (aReader readBits: (BlockWidths at: symbol + 1))
]

{ #category : 'reading' }
BrotliBlockSwitch >> readNextFrom: aReader [
	"Go to the next block, and answer its length."

	| symbol next |
	count = 1 ifTrue: [ aReader signalError: 'A block goes on after its end' ].
	symbol := aReader readSymbol: typeTable.
	next := symbol = 0
		        ifTrue: [ previousType ]
		        ifFalse: [
				        symbol = 1
					        ifTrue: [ type + 1 ]
					        ifFalse: [ symbol - 2 ] ].
	previousType := type.
	type := next >= count
		        ifTrue: [ next - count ]
		        ifFalse: [ next ].
	^ self readLengthFrom: aReader
]

{ #category : 'accessing' }
BrotliBlockSwitch >> type [

	^ type
]
