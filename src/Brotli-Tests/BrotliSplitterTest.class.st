Class {
	#name : 'BrotliSplitterTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliSplitterTest >> symbols [
	"5000 small numbers, 3000 large ones, and 4000 small ones."

	| random |
	random := Random seed: 1.
	^ ByteArray streamContents: [ :stream |
		  #( 5000 0 3000 100 4000 0 ) pairsDo: [ :count :first |
			  count timesRepeat: [ stream nextPut: first + (random nextInteger: 16) ] ] ]
]

{ #category : 'tests' }
BrotliSplitterTest >> testFineSplitter [

	| split |
	split := (BrotliFineSplitter new pieceSize: 512) splitOf: self symbols size: 12000 alphabetSize: 256.
	self assert: split types asArray equals: #( 0 1 0 ).
	self assert: split lengths asArray equals: #( 5000 3000 4000 )
]

{ #category : 'tests' }
BrotliSplitterTest >> testNoSymbols [

	{
		BrotliSplitter.
		BrotliFineSplitter } do: [ :each |
			| split |
			split := (each new pieceSize: 512) splitOf: #[  ] size: 0 alphabetSize: 256.
			self assert: split typeCount equals: 1.
			self assert: split lengths sum equals: 0 ]
]

{ #category : 'tests' }
BrotliSplitterTest >> testOneSort [

	{
		BrotliSplitter.
		BrotliFineSplitter } do: [ :each |
			| split |
			split := (each new pieceSize: 512) splitOf: (self symbols first: 5000) size: 5000 alphabetSize: 256.
			self assert: split types asArray equals: #( 0 ).
			self assert: split lengths asArray equals: #( 5000 ) ]
]

{ #category : 'tests' }
BrotliSplitterTest >> testSplitter [
	"It cuts only at the borders of the pieces."

	| split |
	split := (BrotliSplitter new pieceSize: 512) splitOf: self symbols size: 12000 alphabetSize: 256.
	self assert: split lengths sum equals: 12000.
	self assert: split types first equals: 0.
	self assert: split types last equals: 0.
	self assert: split typeCount > 1
]
