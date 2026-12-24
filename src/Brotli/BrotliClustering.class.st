"
I put histograms together in groups, so that one prefix code for each group needs few bits in all. I join the two groups that save the most, again and again, until nothing is saved any more.

	histograms := #( 'aabb' 'xyz' 'abab' ) collect: [ :string |
		              (BrotliHistogram ofSize: 256)
			              addAll: string asByteArray from: 1 to: string size;
			              yourself ].
	clustering := BrotliClustering on: histograms.
	clustering groups. ""a histogram for each group""
	clustering numbers. ""for each histogram, the number of its group, from 1 on""

An empty histogram, or nil, has the number of the one before it.
"
Class {
	#name : 'BrotliClustering',
	#superclass : 'Object',
	#instVars : [
		'groups',
		'numbers',
		'gains',
		'maximum'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'instance creation' }
BrotliClustering class >> on: aCollection [

	^ self on: aCollection maximum: 256
]

{ #category : 'instance creation' }
BrotliClustering class >> on: aCollection maximum: anInteger [
	"With at most so many groups."

	^ self new setHistograms: aCollection maximum: anInteger
]

{ #category : 'accessing' }
BrotliClustering >> groups [

	^ groups
]

{ #category : 'private' }
BrotliClustering >> join: other to: one [

	| histogram |
	histogram := groups at: one.
	histogram addHistogram: (groups at: other).
	groups at: other put: nil.
	gains at: other put: nil.
	numbers withIndexDo: [ :number :index | number = other ifTrue: [ numbers at: index put: one ] ].
	groups withIndexDo: [ :group :index |
			| gain |
			gain := (group isNil or: [ index = one ]) ifFalse: [ histogram gainWith: group ].
			index < one
				ifTrue: [ (gains at: index) ifNotNil: [ :row | row at: one put: gain ] ]
				ifFalse: [ (gains at: one) at: index put: gain ].
			index < other ifTrue: [ (gains at: index) ifNotNil: [ :row | row at: other put: nil ] ] ]
]

{ #category : 'private' }
BrotliClustering >> joinGroups [
	"`gains` has the units that each two groups save together, the first one with the lower number."

	| left |
	left := groups size.
	gains := (1 to: left) collect: [ :one |
			         | row |
			         row := Array new: left.
			         one + 1 to: left do: [ :other | row at: other put: ((groups at: one) gainWith: (groups at: other)) ].
			         row ].
	[ left > 1 ] whileTrue: [
			| best one other |
			best := SmallInteger minVal.
			gains withIndexDo: [ :row :first |
					row ifNotNil: [
							first + 1 to: row size do: [ :second |
									| gain |
									gain := row at: second.
									(gain isNotNil and: [ gain > best ]) ifTrue: [
											best := gain.
											one := first.
											other := second ] ] ] ].
			(best <= 0 and: [ left <= maximum ]) ifTrue: [ ^ self ].
			self join: other to: one.
			left := left - 1 ]
]

{ #category : 'accessing' }
BrotliClustering >> numbers [

	^ numbers
]

{ #category : 'accessing' }
BrotliClustering >> numbers: aCollection [

	numbers := aCollection
]

{ #category : 'private' }
BrotliClustering >> renumber [
	"Close the gaps."

	| places |
	places := Array new: groups size.
	groups := OrderedCollection streamContents: [ :stream |
			          groups withIndexDo: [ :group :index |
					          group ifNotNil: [
							          stream nextPut: group.
							          places at: index put: stream position ] ] ].
	numbers := numbers collect: [ :each | places at: each ]
]

{ #category : 'initialization' }
BrotliClustering >> setHistograms: aCollection maximum: anInteger [

	| place |
	maximum := anInteger.
	groups := OrderedCollection new.
	numbers := Array new: aCollection size.
	place := 1.
	aCollection withIndexDo: [ :histogram :index |
			(histogram isNil or: [ histogram isEmpty ]) ifFalse: [
					groups add: ((BrotliHistogram ofSize: histogram counts size)
							 addHistogram: histogram;
							 yourself).
					place := groups size ].
			numbers at: index put: place ].
	groups isEmpty ifTrue: [ groups add: (BrotliHistogram ofSize: 1) ].
	self
		joinGroups;
		renumber
]
