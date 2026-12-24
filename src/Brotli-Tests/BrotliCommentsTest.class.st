"
I run the examples in the comments of the classes. An example is a group of lines that begin with a tab.
"
Class {
	#name : 'BrotliCommentsTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Resources',
	#package : 'Brotli-Tests',
	#tag : 'Resources'
}

{ #category : 'private' }
BrotliCommentsTest >> examplesIn: aString [

	| examples example |
	examples := OrderedCollection new.
	example := nil.
	aString linesDo: [ :line |
			(line beginsWith: String tab)
				ifTrue: [
						example ifNil: [ examples add: (example := OrderedCollection new) ].
						example add: line ]
				ifFalse: [ example := nil ] ].
	^ examples collect: [ :lines | String cr join: lines ]
]

{ #category : 'private' }
BrotliCommentsTest >> package [

	^ 'Brotli' asPackage
]

{ #category : 'private' }
BrotliCommentsTest >> run: aString of: aClass [
	"Like a playground, this declares the variables."

	| names code |
	names := (aString allRegexMatches: '\b[a-z]\w* \:=') collect: [ :each | each allButLast: 3 ] as: Set.
	code := (aString trimLeft beginsWith: '|')
		        ifTrue: [ aString ]
		        ifFalse: [
				        '| {1} | {2}' format: {
						        (' ' join: names).
						        aString } ].
	[ Smalltalk compiler evaluate: code ]
		on: Error
		do: [ :error | self fail: aClass name , ': ' , error description ]
]

{ #category : 'tests' }
BrotliCommentsTest >> testExamples [

	| count |
	count := 0.
	self package classes do: [ :class |
			(self examplesIn: class comment) do: [ :example |
					self run: example of: class.
					count := count + 1 ] ].
	self assert: count > 10
]
