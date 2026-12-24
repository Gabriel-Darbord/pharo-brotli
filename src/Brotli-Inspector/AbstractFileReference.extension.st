Extension { #name : 'AbstractFileReference' }

{ #category : '*Brotli-Inspector' }
AbstractFileReference >> inspectionBrotli: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Brotli'>
	| report notebook |
	report := BrotliReport onFile: self.
	notebook := aBuilder newNotebook.
	notebook
		addPage: (SpNotebookPage title: 'Bytes' provider: [ report inspectionShares: aBuilder ]);
		addPage: (SpNotebookPage title: 'Blocks' provider: [ report inspectionBlocks: aBuilder ]).
	^ notebook
]

{ #category : '*Brotli-Inspector' }
AbstractFileReference >> inspectionBrotliContext: aContext [
	"To read a larger file here would take too long."

	aContext active: (self isFile and: [ self extension = 'br' and: [ self size <= (1 << 24) ] ])
]
