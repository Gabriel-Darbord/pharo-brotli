Class {
	#name : 'BrotliPrefixCodeTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliPrefixCodeTest >> assertCanBeRead: counts [
	"A reader must get the same code from what the writer writes."

	| code writer reader table |
	code := BrotliPrefixCode ofCounts: counts.
	writer := BrotliBitWriter new.
	code writeOn: writer.
	counts withIndexDo: [ :count :index | count > 0 ifTrue: [ code write: index - 1 on: writer ] ].
	reader := BrotliBitReader onBytes: writer contents.
	table := reader readPrefixCodeOf: counts size.
	counts withIndexDo: [ :count :index | count > 0 ifTrue: [ self assert: (reader readSymbol: table) equals: index - 1 ] ].
	self assert: reader bitPosition + 7 // 8 equals: writer contents size
]

{ #category : 'tests' }
BrotliPrefixCodeTest >> testEqualLengths [
	"All tokens of the description are the same."

	self assertCanBeRead: (Array new: 256 withAll: 1).
	self assertCanBeRead: (Array new: 8 withAll: 1)
]

{ #category : 'tests' }
BrotliPrefixCodeTest >> testFewSymbols [

	self assertCanBeRead: (Array new: 256 withAll: 0).
	self assertCanBeRead: ((Array new: 256 withAll: 0)
			 at: 201 put: 7;
			 yourself).
	self assertCanBeRead: ((Array new: 256 withAll: 0)
			 at: 201 put: 7;
			 at: 5 put: 7;
			 yourself).
	self assertCanBeRead: ((Array new: 256 withAll: 0)
			 at: 201 put: 9;
			 at: 5 put: 7;
			 at: 256 put: 1;
			 yourself).
	self assertCanBeRead: ((Array new: 256 withAll: 0)
			 at: 201 put: 9;
			 at: 5 put: 7;
			 at: 256 put: 8;
			 at: 1 put: 8;
			 yourself).
	self assertCanBeRead: ((Array new: 256 withAll: 0)
			 at: 201 put: 9;
			 at: 5 put: 70;
			 at: 256 put: 1;
			 at: 1 put: 2;
			 yourself)
]

{ #category : 'tests' }
BrotliPrefixCodeTest >> testLengths [

	self assert: (BrotliPrefixCode ofCounts: #( 10 0 1 3 )) lengths equals: #[ 1 0 2 2 ].
	self assert: (BrotliPrefixCode ofCounts: #( 1 1 2 4 8 )) lengths equals: #[ 4 4 3 2 1 ].
	self assert: (BrotliPrefixCode ofCounts: #( 10 0 1 3 )) dataWidth equals: 18
]

{ #category : 'tests' }
BrotliPrefixCodeTest >> testLongest [
	"With these counts, the best code has a length for each symbol."

	| counts |
	counts := (1 to: 20) collect: [ :each | 1 << each ].
	#( 15 8 5 ) do: [ :longest |
			| lengths |
			lengths := (BrotliPrefixCode ofCounts: counts longest: longest) lengths.
			self assert: lengths max <= longest.
			self assert: (lengths inject: 0 into: [ :sum :length | sum + (1 / (1 << length)) ]) equals: 1 ]
]

{ #category : 'tests' }
BrotliPrefixCodeTest >> testRandomCounts [

	| random |
	random := Random seed: 42.
	200 timesRepeat: [
			| largest |
			largest := 1 << (random nextInteger: 20).
			self assertCanBeRead: ((1 to: (random nextInteger: 704)) collect: [ :each |
						 random next < 0.3
							 ifTrue: [ 0 ]
							 ifFalse: [ random nextInteger: largest ] ]) ]
]

{ #category : 'tests' }
BrotliPrefixCodeTest >> testRepeats [
	"Runs of all sizes, of zeros and of equal lengths."

	1 to: 90 do: [ :run |
			self assertCanBeRead:
				(Array new: run withAll: 1) , (Array new: run withAll: 0) , #( 1000 2 3 4 5 ) , (Array new: run withAll: 9) , #( 0 0 ) ]
]
