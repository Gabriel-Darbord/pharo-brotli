Class {
	#name : 'BrotliTableBuilderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Reading',
	#package : 'Brotli-Tests',
	#tag : 'Reading'
}

{ #category : 'private' }
BrotliTableBuilderTest >> symbolOf: code in: table [
	"Read a code that is written with the digits 0 and 1, and check that all its bits are used."

	| writer reader symbol |
	writer := BrotliBitWriter new.
	code do: [ :digit | writer write: digit digitValue width: 1 ].
	writer write: 0 width: 16.
	reader := BrotliBitReader onBytes: writer contents.
	symbol := reader readSymbol: table.
	self assert: reader bitPosition equals: code size.
	^ symbol
]

{ #category : 'tests' }
BrotliTableBuilderTest >> testCodeOfRfc [
	"The example of RFC 7932, section 3.2: the symbols A to H have the lengths 3 3 3 3 3 2 4 4, so that F has the code 00, A has 010, and H has 1111."

	| table |
	table := BrotliTableBuilder tableOfLengths: #( 3 3 3 3 3 2 4 4 ).
	self assert: (self symbolOf: '00' in: table) equals: 5.
	self assert: (self symbolOf: '010' in: table) equals: 0.
	self assert: (self symbolOf: '110' in: table) equals: 4.
	self assert: (self symbolOf: '1110' in: table) equals: 6.
	self assert: (self symbolOf: '1111' in: table) equals: 7
]

{ #category : 'tests' }
BrotliTableBuilderTest >> testLongCodes [
	"One code of each length from 1 to 14, and two codes of 15 bits."

	| table |
	table := BrotliTableBuilder tableOfLengths: (1 to: 15) asArray , #( 15 ).
	1 to: 15 do: [ :length | self assert: (self symbolOf: (String new: length - 1 withAll: $1) , '0' in: table) equals: length - 1 ].
	self assert: (self symbolOf: (String new: 15 withAll: $1) in: table) equals: 15
]

{ #category : 'tests' }
BrotliTableBuilderTest >> testManyLongCodes [
	"All 1024 codes have ten bits, so each part of the table is for two codes."

	| table |
	table := BrotliTableBuilder tableOfLengths: (Array new: 1024 withAll: 10).
	#( 0 1 2 511 512 1000 1023 ) do: [ :symbol |
		self assert: (self symbolOf: ((symbol printStringBase: 2) padLeftTo: 10 with: $0) in: table) equals: symbol ]
]

{ #category : 'tests' }
BrotliTableBuilderTest >> testOneSymbolNeedsNoBits [

	| table |
	table := BrotliTableBuilder tableOf: #( 200 ) counts: (Array new: 15 withAll: 0).
	self assert: table asSet asArray equals: { (200 * 16) }
]
