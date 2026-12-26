// sylvester (pulled in through @omnivore/text-to-speech-handler > natural)
// replaces Math.sign with a version that returns 1 for 0. That breaks the
// TypeScript compiler, which ts-node still needs for the files loaded after it.
Object.defineProperty(Math, 'sign', { value: Math.sign, writable: false })
