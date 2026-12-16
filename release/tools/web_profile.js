// Acquire before Godot loads IndexedDB. Keep the lock until this document goes away.
async function startWithProfile(options) {
    if (!navigator.locks || !window.indexedDB) {
        throw new Error('Open the game in a secure browser with local storage enabled.');
    }
    return new Promise((resolve, reject) => {
        navigator.locks.request('dont-touch-me-save', {ifAvailable: true}, async lock => {
            if (!lock) {
                throw new Error('This game is open in another tab. Close it, then reload this page.');
            }
            window.dtmProfileLocked = true;
            await engine.startGame(options);
            resolve();
            await new Promise(() => {});
        }).catch(reject);
    });
}
