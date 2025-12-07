# Warning Sound Setup

## How to Add Custom Warning Sound

1. **Download or create a warning sound file:**
   - Format: MP3, WAV, or OGG
   - Duration: 1-3 seconds recommended
   - Name: `warning.mp3`

2. **Place the file in this directory:**
   ```
   assets/sounds/warning.mp3
   ```

3. **Recommended warning sounds:**
   - Emergency beep
   - Alert tone
   - Warning chime
   - Safety alarm

4. **Free sound sources:**
   - https://freesound.org/
   - https://www.zapsplat.com/
   - https://mixkit.co/free-sound-effects/

## Current Behavior

- **With custom sound**: Plays your custom warning.mp3 file
- **Without custom sound**: Uses system alert beeps (3 quick beeps every 2 seconds)
- **Duration**: Plays for 20 seconds or until dialog is dismissed

## Testing

The app will automatically detect if the custom sound file exists and use it, otherwise it will fall back to system sounds.
