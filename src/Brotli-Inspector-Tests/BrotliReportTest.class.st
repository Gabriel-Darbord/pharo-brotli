Class {
	#name : 'BrotliReportTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Inspector-Tests',
	#package : 'Brotli-Inspector-Tests'
}

{ #category : 'private' }
BrotliReportTest >> assertComplete: aReport [
	"Each bit and each byte has its place."

	self assert: aReport error isNil.
	self assert: (aReport shares sumNumbers: [ :pair | pair value ]) equals: aReport packedSize * 8.
	aReport shares do: [ :pair | self assert: pair value >= 0 ].
	self assert: (aReport sources sumNumbers: [ :pair | pair value ]) equals: aReport size
]

{ #category : 'tests' }
BrotliReportTest >> testFilePane [
	"Only files of a small enough size and with the right name have the pane."

	| folder isActive |
	folder := FileSystem memory root.
	isActive := [ :file |
		            | context |
		            context := StInspectionContext new.
		            file inspectionBrotliContext: context.
		            context isActive ].
	#( 'a.br' 'a.txt' ) do: [ :name |
		folder / name binaryWriteStreamDo: [ :stream | stream nextPutAll: (Brotli compress: #[ 1 2 3 ]) ] ].
	(folder / 'folder.br') createDirectory.
	self assert: (isActive value: folder / 'a.br').
	self deny: (isActive value: folder / 'a.txt').
	self deny: (isActive value: folder / 'folder.br').
	self assert: (folder / 'a.br' inspectionBrotli: SpPresenter new) pages size equals: 2
]

{ #category : 'tests' }
BrotliReportTest >> testLevels [

	1 to: 4 do: [ :level |
			| report |
			report := BrotliReport onBytes: (Brotli compress: self text asByteArray level: level).
			self assert: report size equals: self text size.
			self assertComplete: report ]
]

{ #category : 'tests' }
BrotliReportTest >> testMetadata [

	| report |
	report := BrotliReport onBytes: #[ 16rAC 3 1 2 3 4 5 6 7 8 3 ].
	self assertComplete: report.
	self assert: report blocks first kind equals: #metadata.
	self assert: report blocks first bytesWidth equals: 64.
	self assert: report size equals: 0
]

{ #category : 'tests' }
BrotliReportTest >> testPanes [

	| report presenter |
	report := BrotliReport onBytes: (Brotli compress: self text asByteArray level: 3).
	presenter := SpPresenter new.
	self assert: (report inspectionBlocks: presenter) items size equals: report blocks size.
	(report inspectionBlocks: presenter) columns do: [ :column | column readObject: report blocks first ].
	self assert: (report inspectionShares: presenter) layout children size equals: 3
]

{ #category : 'tests' }
BrotliReportTest >> testSmall [
	"One stored block, and the empty one at the end. The file ends in the header of that one."

	| report |
	report := BrotliReport onBytes: #[ 16r0B 16r02 16r80 97 98 99 100 101 3 ].
	self assertComplete: report.
	self assert: (report blocks collect: [ :block | block kind ] as: Array) equals: #( #stored #empty ).
	self assert: report blocks first storedSize equals: 5.
	self assert: report blocks second firstBit equals: 64
]

{ #category : 'tests' }
BrotliReportTest >> testWords [

	| report |
	report := BrotliReport onBytes: (Brotli compress: 'The government of International and' asByteArray level: 4).
	self assert: report blocks first wordCount > 0.
	self assertComplete: report
]

{ #category : 'tests' }
BrotliReportTest >> testWrongData [

	| bytes report |
	bytes := Brotli compress: self text asByteArray level: 2.
	report := BrotliReport onBytes: (bytes first: bytes size // 2).
	self assert: (report error includesSubstring: 'ends too early').
	self denyEmpty: report blocks.
	self assert: (report summary includesSubstring: 'Wrong data').
	report := BrotliReport onBytes: #[  ].
	self assertEmpty: report blocks
]

{ #category : 'private' }
BrotliReportTest >> text [

	^ String streamContents: [ :stream |
			  1 to: 3000 do: [ :each |
					  stream
						  << 'The government of line ';
						  print: each * each;
						  lf ] ]
]
