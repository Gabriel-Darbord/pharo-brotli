"
I say how the symbols of one kind are cut into blocks. Each block has a type from 0 on, and all blocks of one type use the same codes (RFC 7932, section 6).

	split := BrotliBlockSplit new.
	split add: 1000 type: 0; add: 500 type: 1; add: 200 type: 1.
	split lengths asArray. ""#( 1000 700 )""
"
Class {
	#name : 'BrotliBlockSplit',
	#superclass : 'Object',
	#instVars : [
		'types',
		'lengths',
		'typeCount'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'adding' }
BrotliBlockSplit >> add: length type: type [
	"Two blocks of one type that follow each other are one block."

	(types isNotEmpty and: [ types last = type ])
		ifTrue: [ lengths at: lengths size put: lengths last + length ]
		ifFalse: [
				types add: type.
				lengths add: length.
				typeCount := typeCount max: type + 1 ]
]

{ #category : 'initialization' }
BrotliBlockSplit >> initialize [

	super initialize.
	types := OrderedCollection new.
	lengths := OrderedCollection new.
	typeCount := 0
]

{ #category : 'accessing' }
BrotliBlockSplit >> lengths [

	^ lengths
]

{ #category : 'accessing' }
BrotliBlockSplit >> typeCount [

	^ typeCount
]

{ #category : 'accessing' }
BrotliBlockSplit >> types [

	^ types
]

{ #category : 'converting' }
BrotliBlockSplit >> withTypes: aCollection [
	"Answer the same blocks with the new type for each old one. The new types get numbers in the order in which they are used."

	| result numbers |
	result := self class new.
	numbers := Dictionary new.
	types
		with: lengths
		do: [ :type :length | result add: length type: (numbers at: (aCollection at: type + 1) ifAbsentPut: [ numbers size ]) ].
	^ result
]
