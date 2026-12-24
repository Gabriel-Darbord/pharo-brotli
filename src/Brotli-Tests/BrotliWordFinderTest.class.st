Class {
	#name : 'BrotliWordFinderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Dictionary',
	#package : 'Brotli-Tests',
	#tag : 'Dictionary'
}

{ #category : 'private' }
BrotliWordFinderTest >> assertWordAt: position of: bytes length: length wordLength: wordLength distance: distance [
	"What the reader makes from the distance is what is in the data."

	| output end |
	output := ByteArray new: 100.
	end := BrotliDictionary builtIn
		       putAt: distance - 1
		       length: wordLength
		       context: 0
		       into: output
		       after: 0
		       ifAbsent: [ self fail: 'There is no such word' ].
	self assert: end equals: length.
	self assert: (output first: length) equals: (bytes copyFrom: position + 1 to: position + length)
]

{ #category : 'private' }
BrotliWordFinderTest >> bytes [

	^ ByteArray streamContents: [ :stream |
			  stream
				  nextPutAll: 'Time, please. THE DOCTYPE html <div class="left"> International and other things' asByteArray;
				  nextPutAll: #[ 13 10 ];
				  nextPutAll: ' of the world, with the name of his mother. The Government, According to' asByteArray ]
]

{ #category : 'tests' }
BrotliWordFinderTest >> testAllPlaces [

	| finder bytes found |
	finder := BrotliWordFinder builtIn.
	bytes := self bytes.
	found := 0.
	0 to: bytes size - 4 do: [ :position |
			(finder
				 findAt: position
				 in: bytes
				 upTo: bytes size - position
				 after: 0
				 betterThan: 0) ifTrue: [
					found := found + 1.
					self
						assertWordAt: position
						of: bytes
						length: finder bestLength
						wordLength: finder bestWordLength
						distance: finder bestDistance ] ].
	self assert: found > 30
]

{ #category : 'tests' }
BrotliWordFinderTest >> testCleanUp [

	| finder |
	BrotliDictionary cleanUp.
	BrotliVocabulary cleanUp.
	finder := BrotliWordFinder builtIn.
	self assert: (finder
			 findAt: 0
			 in: self bytes
			 upTo: 12
			 after: 0
			 betterThan: 0)
]

{ #category : 'tests' }
BrotliWordFinderTest >> testCollector [
	"All lengths are words of the dictionary, and the longest one is not shorter than the best one."

	| finder collector bytes |
	finder := BrotliWordFinder builtIn.
	collector := BrotliWordCollector builtIn.
	bytes := self bytes.
	0 to: bytes size - 4 do: [ :position |
			finder
				findAt: position
				in: bytes
				upTo: bytes size - position
				after: 0
				betterThan: 0.
			collector
				findAllAt: position
				in: bytes
				upTo: bytes size - position
				after: 0.
			self assert: collector longest >= finder bestLength.
			1 to: collector longest do: [ :length |
					(collector distances at: length) > 0 ifTrue: [
							self
								assertWordAt: position
								of: bytes
								length: length
								wordLength: (collector wordLengths at: length)
								distance: (collector distances at: length) ] ] ]
]

{ #category : 'tests' }
BrotliWordFinderTest >> testFindAt [

	| finder |
	finder := BrotliWordFinder builtIn.
	self assert: (finder
			 findAt: 0
			 in: self bytes
			 upTo: 12
			 after: 0
			 betterThan: 0).
	self assert: finder bestLength equals: 6.
	self assert: finder bestWordLength equals: 4.
	self
		assertWordAt: 0
		of: self bytes
		length: 6
		wordLength: 4
		distance: finder bestDistance.
	self deny: (finder
			 findAt: 0
			 in: self bytes
			 upTo: 3
			 after: 0
			 betterThan: 0).
	self deny: (finder
			 findAt: 0
			 in: 'qzxjqzxj' asByteArray
			 upTo: 8
			 after: 0
			 betterThan: 0)
]
