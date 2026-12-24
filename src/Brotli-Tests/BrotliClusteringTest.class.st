Class {
	#name : 'BrotliClusteringTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliClusteringTest >> histogramFrom: first to: last [
	"A thousand symbols, as often as each other."

	| histogram |
	histogram := BrotliHistogram ofSize: 64.
	1 to: 1000 do: [ :each | histogram add: first + (each \\ (last - first + 1)) ].
	^ histogram
]

{ #category : 'tests' }
BrotliClusteringTest >> testEmptyOnes [
	"They can have any number, so they take that of the one before them."

	| clustering |
	clustering := BrotliClustering on: {
			              nil.
			              (self histogramFrom: 0 to: 7).
			              (BrotliHistogram ofSize: 64).
			              (self histogramFrom: 20 to: 27).
			              nil }.
	self assert: clustering numbers equals: #( 1 1 1 2 2 ).
	self assert: (BrotliClustering on: { nil }) groups size equals: 1
]

{ #category : 'tests' }
BrotliClusteringTest >> testJoins [

	| histograms clustering |
	histograms := {
		              (self histogramFrom: 0 to: 7).
		              (self histogramFrom: 20 to: 27).
		              (self histogramFrom: 0 to: 7).
		              (self histogramFrom: 20 to: 27) }.
	clustering := BrotliClustering on: histograms.
	self assert: clustering numbers equals: #( 1 2 1 2 ).
	self assert: (clustering groups collect: [ :each | each total ] as: Array) equals: #( 2000 2000 ).
	self assert: histograms first total equals: 1000
]

{ #category : 'tests' }
BrotliClusteringTest >> testMaximum [
	"More groups than allowed are joined, although this needs more bits."

	| clustering |
	clustering := BrotliClustering on: ((0 to: 7) collect: [ :each | self histogramFrom: each * 8 to: each * 8 + 7 ]) maximum: 3.
	self assert: clustering groups size equals: 3.
	self assert: clustering numbers asSet size equals: 3
]
