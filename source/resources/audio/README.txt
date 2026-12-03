ChickaD audio assets
====================

Add your audio files to this folder using these exact filenames:

  backgroundmusic.mp3  - gameplay background music
  mainmenumusic.mp3    - main menu background music
  click.mp3            - standard button-click sound effect
  confirm.mp3          - main-menu confirmation sound effect

The game expects these paths relative to the ChickaD_Game_Engine folder:

  source/resources/audio/backgroundmusic.mp3
  source/resources/audio/mainmenumusic.mp3
  source/resources/audio/click.mp3
  source/resources/audio/confirm.mp3

Audio files are optional while developing. Missing files are skipped safely;
no empty placeholder MP3 files are needed. If confirm.mp3 is missing, main-menu
buttons use click.mp3 as a fallback.
