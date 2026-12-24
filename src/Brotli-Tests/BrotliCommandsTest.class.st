Class {
	#name : 'BrotliCommandsTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'tests' }
BrotliCommandsTest >> testDistanceCodes [
	"The last distances are 4, 11, 15 and 16 at first."

	| commands |
	commands := BrotliCommands new.
	self assert: (#( 4 11 15 16 ) collect: [ :each | commands codeOf: each ]) equals: #( 0 1 2 3 ).
	self assert: (#( 3 5 2 6 1 7 ) collect: [ :each | commands codeOf: each ]) equals: #( 4 5 6 7 8 9 ).
	self assert: (#( 10 12 9 13 8 14 ) collect: [ :each | commands codeOf: each ]) equals: #( 10 11 12 13 14 15 ).
	self assert: (commands codeOf: 100) equals: 115
]

{ #category : 'tests' }
BrotliCommandsTest >> testForgetCommands [

	| commands |
	commands := BrotliCommands new.
	commands
		insert: 0 copy: 4 distance: 100;
		begin;
		insert: 0 copy: 4 distance: 200;
		forgetCommands.
	self assert: commands size equals: 0.
	self assert: commands last equals: 100
]

{ #category : 'tests' }
BrotliCommandsTest >> testGrows [

	| commands |
	commands := BrotliCommands new.
	1 to: 5000 do: [ :each | commands insert: each copy: 4 distance: each ].
	self assert: (commands insertLengths first: 5000) asArray equals: (1 to: 5000) asArray
]

{ #category : 'tests' }
BrotliCommandsTest >> testLastDistances [

	| commands |
	commands := BrotliCommands new.
	commands
		insert: 0 copy: 4 distance: 100;
		insert: 0 copy: 4 distance: 100;
		insert: 0
		word: 5
		advance: 6
		distance: 1000;
		insert: 0 copy: 4 distance: 4.
	self assert: (commands distanceCodes first: commands size) asArray equals: #( 115 0 1015 1 ).
	self assert: (commands advances first: commands size) asArray equals: #( 4 4 6 4 ).
	self
		assert: {
				commands last.
				commands second.
				commands third.
				commands fourth }
		equals: #( 4 100 4 11 )
]
