Class {
	#name : 'BrotliMatcherTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliMatcherTest >> commandsOf: bytes level: level [

	^ (BrotliMatcher ofLevel: level)
		  window: 65520;
		  buffer: bytes;
		  findFrom: 0 to: bytes size;
		  commands
]

{ #category : 'private' }
BrotliMatcherTest >> copiesOf: commands [
	"The number of literals, and the length and the code of the copies."

	^ (1 to: commands size) collect: [ :index |
			  {
				  (commands insertLengths at: index).
				  (commands advances at: index).
				  (commands distanceCodes at: index) } ]
]

{ #category : 'private' }
BrotliMatcherTest >> matchersDo: aBlock [

	1 to: 4 do: [ :level | aBlock value: ((BrotliMatcher ofLevel: level) window: 65520) ]
]

{ #category : 'tests' }
BrotliMatcherTest >> testNextBlock [
	"A copy can come from the block before."

	| bytes |
	bytes := self twoHundredBytes , self twoHundredBytes.
	self matchersDo: [ :matcher |
			matcher
				buffer: bytes;
				findFrom: 0 to: 200;
				findFrom: 200 to: 400.
			self assert: (self copiesOf: matcher commands) asArray equals: #( #( 0 200 215 ) ) ]
]

{ #category : 'tests' }
BrotliMatcherTest >> testRepeat [
	"The second time, all is one copy."

	| bytes |
	bytes := self twoHundredBytes , self twoHundredBytes , #[ 1 1 ].
	self matchersDo: [ :matcher |
			matcher
				buffer: bytes;
				findFrom: 0 to: 402.
			self assert: (self copiesOf: matcher commands) first equals: #( 200 200 215 ) ]
]

{ #category : 'tests' }
BrotliMatcherTest >> testRunOfOneByte [
	"The copy begins after the first byte. Its distance of 1 is the last one minus 3."

	| bytes |
	bytes := ByteArray new: 100000 withAll: 7.
	self matchersDo: [ :matcher |
			matcher
				buffer: bytes;
				findFrom: 0 to: bytes size.
			self assert: (self copiesOf: matcher commands) asArray equals: #( #( 1 99999 8 ) ) ]
]

{ #category : 'tests' }
BrotliMatcherTest >> testWindow [
	"The repeat is too far away."

	| bytes |
	bytes := self twoHundredBytes , self twoHundredBytes.
	self matchersDo: [ :matcher |
			matcher
				window: 199;
				buffer: bytes;
				findFrom: 0 to: 400.
			self assert: (self copiesOf: matcher commands) asArray equals: #( #( 400 0 0 ) ) ]
]

{ #category : 'tests' }
BrotliMatcherTest >> testWords [
	"Only the last two levels look for words of the dictionary. 'International' has 13 letters."

	| bytes |
	bytes := 'International' asByteArray.
	#( 1 2 ) do: [ :level | self assert: (self copiesOf: (self commandsOf: bytes level: level)) asArray equals: #( #( 13 0 0 ) ) ].
	#( 3 4 ) do: [ :level | self assert: (self copiesOf: (self commandsOf: bytes level: level)) first second equals: 13 ]
]

{ #category : 'private' }
BrotliMatcherTest >> twoHundredBytes [
	"Nothing repeats in them, and there is no word of the dictionary."

	^ (0 to: 199) collect: [ :each | each * 73 + 128 bitAnd: 255 ] as: ByteArray
]
