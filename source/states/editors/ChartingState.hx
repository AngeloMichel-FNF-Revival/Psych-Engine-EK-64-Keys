package states.editors;
import flash.geom.Rectangle;
import haxe.Json;
import haxe.format.JsonParser;
import haxe.io.Bytes;
import flixel.FlxObject;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUICheckBox;
import flixel.addons.ui.FlxUIInputText;
import flixel.addons.ui.FlxUIDropDownMenu;
import flixel.addons.ui.FlxUINumericStepper;
import flixel.addons.ui.FlxUISlider;
import flixel.addons.ui.FlxUITabMenu;
import flixel.group.FlxGroup;
import flixel.ui.FlxButton;
import flixel.util.FlxSort;
import lime.media.AudioBuffer;
import lime.utils.Assets;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.media.Sound;
import openfl.net.FileReference;
import openfl.utils.Assets as OpenFlAssets;
import backend.Song;
import backend.Section;
import backend.StageData;
import objects.Note;
import objects.StrumNote;
import objects.NoteSplash;
import objects.HealthIcon;
import objects.AttachedSprite;
import objects.Character;
import substates.Prompt;
#if sys
import flash.media.Sound;
#end
@:access(flixel.sound.FlxSound._sound)
@:access(openfl.media.Sound.__buffer)
class ChartingState extends MusicBeatState
{
	public static var noteTypeList:Array<String> = ['','Alt Animation','Hey!','Hurt Note','GF Sing','No Animation'];
	public var ignoreWarnings = false;
	var curNoteTypes:Array<String> = [];
	var undos = [];
	var redos = [];
	var eventStuff:Array<Dynamic> = [
		['', "Nothing."],
		['Dadbattle Spotlight', "Value 1: 0/1 = ON/OFF, 2 = Dad, 3 = BF"],
		['Hey!', "Value 1: BF, GF, or Both. Value 2: Duration"],
		['Set GF Speed', "Value 1: Speed integer"],
		['Philly Glow', "Value 1: 0/1/2"],
		['Kill Henchmen', "For Mom's songs"],
		['Add Camera Zoom', "Value 1: Cam zoom, Value 2: UI zoom"],
		['BG Freaks Expression', "School Stage only"],
		['Trigger BG Ghouls', "SchoolEvil Stage only"],
		['Play Animation', "Value 1: Anim, Value 2: Character"],
		['Camera Follow Pos', "Value 1: X, Value 2: Y"],
		['Alt Idle Animation', "Value 1: Char, Value 2: Suffix"],
		['Screen Shake', "Value 1: Cam, Value 2: HUD"],
		['Change Character', "Value 1: Char, Value 2: Name"],
		['Change Scroll Speed', "Value 1: Mult, Value 2: Time"],
		['Set Property', "Value 1: Var, Value 2: Val"],
		['Play Sound', "Value 1: Sound, Value 2: Volume"]
	];
	var _file:FileReference;
	var UI_box:FlxUITabMenu;
	public static var goToPlayState:Bool = false;
	public static var curSec:Int = 0;
	public static var lastSection:Int = 0;
	private static var lastSong:String = '';
	var bpmTxt:FlxText;
	var camPos:FlxObject;
	var strumLine:FlxSprite;
	var quant:AttachedSprite;
	var strumLineNotes:FlxTypedGroup<StrumNote>;
	var curSong:String = 'Test';
	var amountSteps:Int = 0;
	var bullshitUI:FlxGroup;
	var highlight:FlxSprite;
	public static var GRID_SIZE:Int = 40;
	var CAM_OFFSET:Int = 360;
	var dummyArrow:FlxSprite;
	var curRenderedSustains:FlxTypedGroup<FlxSprite>;
	var curRenderedNotes:FlxTypedGroup<Note>;
	var curRenderedNoteType:FlxTypedGroup<FlxText>;
	var nextRenderedSustains:FlxTypedGroup<FlxSprite>;
	var nextRenderedNotes:FlxTypedGroup<Note>;
	var gridBG:FlxSprite;
	var nextGridBG:FlxSprite;
	var daquantspot = 0;
	var curEventSelected:Int = 0;
	var curUndoIndex = 0;
	var curRedoIndex = 0;
	var _song:SwagSong;
	var curSelectedNote:Array<Dynamic> = null;
	var playbackSpeed:Float = 1;
	var vocals:FlxSound = null;
	var opponentVocals:FlxSound = null;
	var leftIcon:HealthIcon;
	var rightIcon:HealthIcon;
	var value1InputText:FlxUIInputText;
	var value2InputText:FlxUIInputText;
	var currentSongName:String;
	var zoomTxt:FlxText;
	var zoomList:Array<Float> = [0.25, 0.5, 1, 2, 3, 4, 6, 8, 12, 16, 24];
	var curZoom:Int = 2;
	private var blockPressWhileTypingOn:Array<FlxUIInputText> = [];
	private var blockPressWhileTypingOnStepper:Array<FlxUINumericStepper> = [];
	private var blockPressWhileScrolling:Array<FlxUIDropDownMenu> = [];
	var waveformSprite:FlxSprite;
	var gridLayer:FlxTypedGroup<FlxSprite>;
	public static var quantization:Int = 16;
	public static var curQuant = 3;
		public var quantizations:Array<Int> = [
		4,
		8,
		12,
		16,
		20,
		24,
		32,
		48,
		64,
		96,
		192
	];
	var text:String = "";
	public static var vortex:Bool = false;
	public var mouseQuant:Bool = false;
	override function create()
	{
		if (PlayState.SONG != null) _song = PlayState.SONG;
		else {
			Difficulty.resetList();
			_song = { song: 'Test', notes: [], events: [], bpm: 150.0, needsVoices: true, player1: 'bf', player2: 'dad', gfVersion: 'gf', speed: 1, stage: 'stage', keyCount: 4 };
			addSection();
			PlayState.SONG = _song;
		}
		if (_song.keyCount == null || _song.keyCount < 1) _song.keyCount = 4;
		if (_song.keyCount > 64) _song.keyCount = 64;
		Note.setKeyCount(_song.keyCount);
		GRID_SIZE = (_song.keyCount > 8) ? Std.int(Math.max(12, Math.floor(320 / _song.keyCount))) : 40;
		vortex = FlxG.save.data.chart_vortex;
		ignoreWarnings = FlxG.save.data.ignoreWarnings;
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.scrollFactor.set();
		bg.color = 0xFF222222;
		add(bg);
		gridLayer = new FlxTypedGroup<FlxSprite>();
		add(gridLayer);
		waveformSprite = new FlxSprite(GRID_SIZE, 0).makeGraphic(1, 1, 0x00FFFFFF);
		add(waveformSprite);
		leftIcon = new HealthIcon('bf');
		rightIcon = new HealthIcon('dad');
		leftIcon.setGraphicSize(0, 45);
		rightIcon.setGraphicSize(0, 45);
		add(leftIcon);
		add(rightIcon);
		leftIcon.setPosition(GRID_SIZE + 10, -100);
		rightIcon.setPosition(GRID_SIZE * (_song.keyCount + 1.2), -100);
		curRenderedSustains = new FlxTypedGroup<FlxSprite>();
		curRenderedNotes = new FlxTypedGroup<Note>();
		curRenderedNoteType = new FlxTypedGroup<FlxText>();
		nextRenderedSustains = new FlxTypedGroup<FlxSprite>();
		nextRenderedNotes = new FlxTypedGroup<Note>();
		FlxG.mouse.visible = true;
		updateJsonData();
		currentSongName = Paths.formatToSongPath(_song.song);
		loadSong();
		reloadGridLayer();
		Conductor.bpm = _song.bpm;
		Conductor.mapBPMChanges(_song);
		if(curSec >= _song.notes.length) curSec = _song.notes.length - 1;
		bpmTxt = new FlxText(1000, 50, 0, "", 16);
		bpmTxt.scrollFactor.set();
		add(bpmTxt);
		strumLine = new FlxSprite(0, 50).makeGraphic(Std.int(GRID_SIZE * (_song.keyCount * 2 + 1)), 4);
		add(strumLine);
		quant = new AttachedSprite('chart_quant','chart_quant');
		quant.animation.addByPrefix('q','chart_quant',0,false);
		quant.animation.play('q', true, false, 0);
		quant.sprTracker = strumLine;
		quant.xAdd = -32;
		quant.yAdd = 8;
		add(quant);
		strumLineNotes = new FlxTypedGroup<StrumNote>();
		for (i in 0...(_song.keyCount * 2)){
			var note:StrumNote = new StrumNote(GRID_SIZE * (i+1), strumLine.y, i % 4, 0);
			note.setGraphicSize(GRID_SIZE, GRID_SIZE);
			note.updateHitbox();
			note.playAnim('static', true);
			strumLineNotes.add(note);
			note.scrollFactor.set(1, 1);
		}
		add(strumLineNotes);
		camPos = new FlxObject(0, 0, 1, 1);
		camPos.setPosition(strumLine.x + CAM_OFFSET, strumLine.y);
		dummyArrow = new FlxSprite().makeGraphic(GRID_SIZE, GRID_SIZE);
		add(dummyArrow);
		var tabs = [
			{name: "Song", label: 'Song'},
			{name: "Section", label: 'Section'},
			{name: "Note", label: 'Note'},
			{name: "Events", label: 'Events'},
			{name: "Charting", label: 'Charting'},
			{name: "Data", label: 'Data'}
		];
		UI_box = new FlxUITabMenu(null, tabs, true);
		UI_box.resize(300, 400);
		UI_box.x = 640 + GRID_SIZE / 2;
		UI_box.y = 25;
		UI_box.scrollFactor.set();
		add(UI_box);
		addSongUI();
		addSectionUI();
		addNoteUI();
		addEventsUI();
		addChartingUI();
		addDataUI();
		updateHeads();
		add(curRenderedSustains);
		add(curRenderedNotes);
		add(curRenderedNoteType);
		add(nextRenderedSustains);
		add(nextRenderedNotes);
		if(lastSong != currentSongName) changeSection();
		lastSong = currentSongName;
		zoomTxt = new FlxText(10, 10, 0, "Zoom: 1 / 1", 16);
		zoomTxt.scrollFactor.set();
		add(zoomTxt);
		updateGrid();
		super.create();
	}
	var check_mute_inst:FlxUICheckBox = null;
	var check_mute_vocals:FlxUICheckBox = null;
	var check_mute_vocals_opponent:FlxUICheckBox = null;
	var check_vortex:FlxUICheckBox = null;
	var check_warnings:FlxUICheckBox = null;
	var playSoundBf:FlxUICheckBox = null;
	var playSoundDad:FlxUICheckBox = null;
	var UI_songTitle:FlxUIInputText;
	var stageDropDown:FlxUIDropDownMenu;
	function addSongUI():Void
	{
		UI_songTitle = new FlxUIInputText(10, 10, 70, _song.song, 8);
		blockPressWhileTypingOn.push(UI_songTitle);
		var check_voices = new FlxUICheckBox(10, 25, null, null, "Has voice track", 100);
		check_voices.checked = _song.needsVoices;
		check_voices.callback = function() { _song.needsVoices = check_voices.checked; };
		var saveButton:FlxButton = new FlxButton(110, 8, "Save", function() { saveLevel(); });
		var reloadSong:FlxButton = new FlxButton(saveButton.x + 90, saveButton.y, "Reload Audio", function() { currentSongName = Paths.formatToSongPath(UI_songTitle.text); updateJsonData(); loadSong(); });
		var stepperBPM:FlxUINumericStepper = new FlxUINumericStepper(10, 70, 1, 1, 1, 400, 3);
		stepperBPM.value = Conductor.bpm;
		stepperBPM.name = 'song_bpm';
		blockPressWhileTypingOnStepper.push(stepperBPM);
		var stepperSpeed:FlxUINumericStepper = new FlxUINumericStepper(10, stepperBPM.y + 35, 0.1, 1, 0.1, 10, 2);
		stepperSpeed.value = _song.speed;
		stepperSpeed.name = 'song_speed';
		blockPressWhileTypingOnStepper.push(stepperSpeed);
		var stepperKeys:FlxUINumericStepper = new FlxUINumericStepper(stepperSpeed.x + 100, stepperSpeed.y, 1, _song.keyCount, 1, 64, 0);
		stepperKeys.value = _song.keyCount;
		stepperKeys.name = 'song_keys';
		blockPressWhileTypingOnStepper.push(stepperKeys);
		var tab_group_song = new FlxUI(null, UI_box);
		tab_group_song.name = "Song";
		tab_group_song.add(UI_songTitle);
		tab_group_song.add(check_voices);
		tab_group_song.add(saveButton);
		tab_group_song.add(reloadSong);
		tab_group_song.add(stepperBPM);
		tab_group_song.add(stepperSpeed);
		tab_group_song.add(stepperKeys);
		tab_group_song.add(new FlxText(stepperBPM.x, stepperBPM.y - 15, 0, 'Song BPM:'));
		tab_group_song.add(new FlxText(stepperKeys.x, stepperKeys.y - 15, 0, 'Keys (1-64):'));
		tab_group_song.add(new FlxText(stepperSpeed.x, stepperSpeed.y - 15, 0, 'Song Speed:'));
		UI_box.addGroup(tab_group_song);
		initPsychCamera().follow(camPos, LOCKON, 999);
	}
	var stepperBeats:FlxUINumericStepper;
	var check_mustHitSection:FlxUICheckBox;
	var check_gfSection:FlxUICheckBox;
	var check_changeBPM:FlxUICheckBox;
	var stepperSectionBPM:FlxUINumericStepper;
	var check_altAnim:FlxUICheckBox;
	function addSectionUI():Void
	{
		var tab_group_section = new FlxUI(null, UI_box);
		tab_group_section.name = 'Section';
		check_mustHitSection = new FlxUICheckBox(10, 15, null, null, "Must hit section", 100);
		check_mustHitSection.name = 'check_mustHit';
		check_mustHitSection.checked = _song.notes[curSec].mustHitSection;
		check_gfSection = new FlxUICheckBox(10, check_mustHitSection.y + 22, null, null, "GF section", 100);
		check_gfSection.name = 'check_gf';
		check_gfSection.checked = _song.notes[curSec].gfSection;
		check_altAnim = new FlxUICheckBox(check_gfSection.x + 120, check_gfSection.y, null, null, "Alt Animation", 100);
		check_altAnim.checked = _song.notes[curSec].altAnim;
		check_altAnim.name = 'check_altAnim';
		stepperBeats = new FlxUINumericStepper(10, 100, 1, 4, 1, 7, 2);
		stepperBeats.value = getSectionBeats();
		stepperBeats.name = 'section_beats';
		blockPressWhileTypingOnStepper.push(stepperBeats);
		check_changeBPM = new FlxUICheckBox(10, stepperBeats.y + 30, null, null, 'Change BPM', 100);
		check_changeBPM.checked = _song.notes[curSec].changeBPM;
		check_changeBPM.name = 'check_changeBPM';
		stepperSectionBPM = new FlxUINumericStepper(10, check_changeBPM.y + 20, 1, Conductor.bpm, 0, 999, 1);
		stepperSectionBPM.value = check_changeBPM.checked ? _song.notes[curSec].bpm : Conductor.bpm;
		stepperSectionBPM.name = 'section_bpm';
		blockPressWhileTypingOnStepper.push(stepperSectionBPM);
		var swapSection:FlxButton = new FlxButton(10, 180, "Swap section", function() {
			var k:Int = _song.keyCount;
			for (i in 0..._song.notes[curSec].sectionNotes.length) {
				var note:Array<Dynamic> = _song.notes[curSec].sectionNotes[i];
				note[1] = (note[1] + k) % (k * 2);
			}
			updateGrid();
		});
		tab_group_section.add(stepperBeats);
		tab_group_section.add(stepperSectionBPM);
		tab_group_section.add(check_mustHitSection);
		tab_group_section.add(check_gfSection);
		tab_group_section.add(check_altAnim);
		tab_group_section.add(check_changeBPM);
		tab_group_section.add(swapSection);
		UI_box.addGroup(tab_group_section);
	}
		var stepperSusLength:FlxUINumericStepper;
	var strumTimeInputText:FlxUIInputText;
	var noteTypeDropDown:FlxUIDropDownMenu;
	var currentType:Int = 0;
	function addNoteUI():Void
	{
		var tab_group_note = new FlxUI(null, UI_box);
		tab_group_note.name = 'Note';
		stepperSusLength = new FlxUINumericStepper(10, 25, Conductor.stepCrochet / 2, 0, 0, Conductor.stepCrochet * 64);
		stepperSusLength.value = 0;
		stepperSusLength.name = 'note_susLength';
		blockPressWhileTypingOnStepper.push(stepperSusLength);
		strumTimeInputText = new FlxUIInputText(10, 65, 180, "0");
		tab_group_note.add(strumTimeInputText);
		blockPressWhileTypingOn.push(strumTimeInputText);
		for (k in noteTypeList) curNoteTypes.push(k);
		var displayNameList:Array<String> = curNoteTypes.copy();
		for (i in 1...displayNameList.length) displayNameList[i] = i + '. ' + displayNameList[i];
		noteTypeDropDown = new FlxUIDropDownMenu(10, 105, FlxUIDropDownMenu.makeStrIdLabelArray(displayNameList, true), function(character:String)
		{
			currentType = Std.parseInt(character);
			if(curSelectedNote != null && curSelectedNote[1] > -1) {
				curSelectedNote[3] = curNoteTypes[currentType];
				updateGrid();
			}
		});
		blockPressWhileScrolling.push(noteTypeDropDown);
		tab_group_note.add(new FlxText(10, 10, 0, 'Sustain length:'));
		tab_group_note.add(new FlxText(10, 50, 0, 'Strum time (in miliseconds):'));
		tab_group_note.add(new FlxText(10, 90, 0, 'Note type:'));
		tab_group_note.add(stepperSusLength);
		tab_group_note.add(strumTimeInputText);
		tab_group_note.add(noteTypeDropDown);
		UI_box.addGroup(tab_group_note);
	}

	var eventDropDown:FlxUIDropDownMenu;
	var descText:FlxText;
	var selectedEventText:FlxText;
	function addEventsUI():Void
	{
		var tab_group_event = new FlxUI(null, UI_box);
		tab_group_event.name = 'Events';
		descText = new FlxText(20, 200, 0, eventStuff[0][0]);
		var leEvents:Array<String> = [];
		for (i in 0...eventStuff.length) leEvents.push(eventStuff[i][0]);
		tab_group_event.add(new FlxText(20, 30, 0, "Event:"));
		eventDropDown = new FlxUIDropDownMenu(20, 50, FlxUIDropDownMenu.makeStrIdLabelArray(leEvents, true), function(pressed:String) {
			var selectedEvent:Int = Std.parseInt(pressed);
			descText.text = eventStuff[selectedEvent][1];
			if (curSelectedNote != null && curSelectedNote[2] == null) {
				curSelectedNote[1][curEventSelected][0] = eventStuff[selectedEvent][0];
				updateGrid();
			}
		});
		blockPressWhileScrolling.push(eventDropDown);
		tab_group_event.add(new FlxText(20, 90, 0, "Value 1:"));
		value1InputText = new FlxUIInputText(20, 110, 100, "");
		blockPressWhileTypingOn.push(value1InputText);
		tab_group_event.add(new FlxText(20, 130, 0, "Value 2:"));
		value2InputText = new FlxUIInputText(20, 150, 100, "");
		blockPressWhileTypingOn.push(value2InputText);
		selectedEventText = new FlxText(20, 180, 250, 'Selected Event: None');
		tab_group_event.add(selectedEventText);
		tab_group_event.add(descText);
		tab_group_event.add(value1InputText);
		tab_group_event.add(value2InputText);
		tab_group_event.add(eventDropDown);
		UI_box.addGroup(tab_group_event);
	}
	var metronome:FlxUICheckBox;
	var mouseScrollingQuant:FlxUICheckBox;
	var metronomeStepper:FlxUINumericStepper;
	var metronomeOffsetStepper:FlxUINumericStepper;
	var disableAutoScrolling:FlxUICheckBox;
	var instVolume:FlxUINumericStepper;
	var voicesVolume:FlxUINumericStepper;
	var voicesOppVolume:FlxUINumericStepper;
	function addChartingUI() {
		var tab_group_chart = new FlxUI(null, UI_box);
		tab_group_chart.name = 'Charting';
		check_mute_inst = new FlxUICheckBox(10, 280, null, null, "Mute Instrumental", 100);
		check_mute_inst.callback = function() { FlxG.sound.music.volume = check_mute_inst.checked ? 0 : instVolume.value; };
		mouseScrollingQuant = new FlxUICheckBox(10, 190, null, null, "Mouse Scrolling Quant", 100);
		check_vortex = new FlxUICheckBox(10, 160, null, null, "Vortex Editor", 100);
		check_warnings = new FlxUICheckBox(10, 120, null, null, "Ignore Warnings", 100);
		check_mute_vocals = new FlxUICheckBox(10, 310, null, null, "Mute Main Vocals", 100);
		check_mute_vocals.callback = function() { if(vocals != null) vocals.volume = check_mute_vocals.checked ? 0 : voicesVolume.value; };
		check_mute_vocals_opponent = new FlxUICheckBox(130, 310, null, null, "Mute Opp. Vocals", 100);
		check_mute_vocals_opponent.callback = function() { if(opponentVocals != null) opponentVocals.volume = check_mute_vocals_opponent.checked ? 0 : voicesOppVolume.value; };
		playSoundBf = new FlxUICheckBox(10, 340, null, null, 'Play Sound (BF)', 100);
		playSoundDad = new FlxUICheckBox(130, 340, null, null, 'Play Sound (Opp)', 100);
		metronome = new FlxUICheckBox(10, 15, null, null, "Metronome", 100);
		metronomeStepper = new FlxUINumericStepper(15, 55, 5, _song.bpm, 1, 1500, 1);
		metronomeOffsetStepper = new FlxUINumericStepper(115, 55, 25, 0, 0, 1000, 1);
		disableAutoScrolling = new FlxUICheckBox(130, 15, null, null, "Disable Autoscroll", 120);
		instVolume = new FlxUINumericStepper(15, 250, 0.1, 1, 0, 1, 1);
		voicesVolume = new FlxUINumericStepper(115, 250, 0.1, 1, 0, 1, 1);
		voicesOppVolume = new FlxUINumericStepper(215, 250, 0.1, 1, 0, 1, 1);
		tab_group_chart.add(metronome);
		tab_group_chart.add(disableAutoScrolling);
		tab_group_chart.add(metronomeStepper);
		tab_group_chart.add(metronomeOffsetStepper);
		tab_group_chart.add(instVolume);
		tab_group_chart.add(voicesVolume);
		tab_group_chart.add(voicesOppVolume);
		tab_group_chart.add(check_mute_inst);
		tab_group_chart.add(check_mute_vocals);
		tab_group_chart.add(check_mute_vocals_opponent);
		tab_group_chart.add(check_vortex);
		tab_group_chart.add(mouseScrollingQuant);
		tab_group_chart.add(check_warnings);
		tab_group_chart.add(playSoundBf);
		tab_group_chart.add(playSoundDad);
		UI_box.addGroup(tab_group_chart);
	}
	function addDataUI()
	{
		var tab_group_data = new FlxUI(null, UI_box);
		tab_group_data.name = 'Data';
		var check_disableNoteRGB = new FlxUICheckBox(10, 10, null, null, "Disable Note RGB", 100);
		check_disableNoteRGB.checked = (_song.disableNoteRGB == true);
		check_disableNoteRGB.callback = function() { _song.disableNoteRGB = check_disableNoteRGB.checked; updateGrid(); };
		var arrowSkinInput = new FlxUIInputText(10, 50, 150, (_song.arrowSkin != null ? _song.arrowSkin : ''), 8);
		arrowSkinInput.name = 'song_arrowSkin';
		blockPressWhileTypingOn.push(arrowSkinInput);
		var splashSkinInput = new FlxUIInputText(10, 90, 150, (_song.splashSkin != null ? _song.splashSkin : ''), 8);
		splashSkinInput.name = 'song_splashSkin';
		blockPressWhileTypingOn.push(splashSkinInput);
		tab_group_data.add(check_disableNoteRGB);
		tab_group_data.add(arrowSkinInput);
		tab_group_data.add(splashSkinInput);
		UI_box.addGroup(tab_group_data);
	}
	function loadSong():Void
	{
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		var file:Dynamic = Paths.voices(currentSongName);
		vocals = new FlxSound();
		if (Std.isOfType(file, Sound) || OpenFlAssets.exists(file)) { vocals.loadEmbedded(file); FlxG.sound.list.add(vocals); }
		var oppFile:Dynamic = Paths.voices(currentSongName, 'Opponent');
		opponentVocals = new FlxSound();
		if (Std.isOfType(oppFile, Sound) || OpenFlAssets.exists(oppFile)) { opponentVocals.loadEmbedded(oppFile); FlxG.sound.list.add(opponentVocals); }
		generateSong();
		FlxG.sound.music.pause();
		Conductor.songPosition = sectionStartTime();
		FlxG.sound.music.time = Conductor.songPosition;
	}
	function generateSong() {
		FlxG.sound.playMusic(Paths.inst(currentSongName), 0.6);
		if (instVolume != null) FlxG.sound.music.volume = instVolume.value;
		if (check_mute_inst != null && check_mute_inst.checked) FlxG.sound.music.volume = 0;
		FlxG.sound.music.pause();
		FlxG.sound.music.onComplete = function() {
			FlxG.sound.music.pause();
			Conductor.songPosition = 0;
			if(vocals != null) { vocals.pause(); vocals.time = 0; }
			if(opponentVocals != null) { opponentVocals.pause(); opponentVocals.time = 0; }
			changeSection();
			curSec = 0;
			updateGrid();
			updateSectionUI();
			vocals.play();
			opponentVocals.play();
		};
	}
	override function getEvent(id:String, sender:Dynamic, data:Dynamic, ?params:Array<Dynamic>)
	{
		if (id == FlxUICheckBox.CLICK_EVENT)
		{
			var check:FlxUICheckBox = cast sender;
			switch (check.getLabel().text)
			{
				case 'Must hit section': _song.notes[curSec].mustHitSection = check.checked; updateGrid(); updateHeads();
				case 'GF section': _song.notes[curSec].gfSection = check.checked; updateGrid(); updateHeads();
				case 'Change BPM': _song.notes[curSec].changeBPM = check.checked;
				case "Alt Animation": _song.notes[curSec].altAnim = check.checked;
			}
		}
		else if (id == FlxUINumericStepper.CHANGE_EVENT && (sender is FlxUINumericStepper))
		{
			var nums:FlxUINumericStepper = cast sender;
			switch(nums.name)
			{
				case 'section_beats': _song.notes[curSec].sectionBeats = nums.value; reloadGridLayer();
				case 'song_speed': _song.speed = nums.value;
				case 'song_keys':
					_song.keyCount = Std.int(nums.value);
					Note.setKeyCount(_song.keyCount);
					PlayState.SONG = _song;
					MusicBeatState.resetState();
				case 'song_bpm': Conductor.mapBPMChanges(_song); Conductor.bpm = nums.value;
				case 'note_susLength': if(curSelectedNote != null && curSelectedNote[2] != null) { curSelectedNote[2] = nums.value; updateGrid(); }
				case 'section_bpm': _song.notes[curSec].bpm = nums.value; updateGrid();
			}
		}
		else if(id == FlxUIInputText.CHANGE_EVENT && (sender is FlxUIInputText)) {
			if(sender == value1InputText && curSelectedNote != null && curSelectedNote[2] == null) { curSelectedNote[1][curEventSelected][1] = value1InputText.text; updateGrid(); }
			else if(sender == value2InputText && curSelectedNote != null && curSelectedNote[2] == null) { curSelectedNote[1][curEventSelected][2] = value2InputText.text; updateGrid(); }
			else if(sender == UI_songTitle) _song.song = UI_songTitle.text;
			else {
				var inp:FlxUIInputText = cast sender;
				if(inp.name == 'song_arrowSkin') _song.arrowSkin = inp.text;
				else if(inp.name == 'song_splashSkin') _song.splashSkin = inp.text;
			}
		}
	}
	function sectionStartTime(add:Int = 0):Float
	{
		var daBPM:Float = _song.bpm;
		var daPos:Float = 0;
		for (i in 0...curSec + add) {
			if(_song.notes[i] != null) {
				if (_song.notes[i].changeBPM) daBPM = _song.notes[i].bpm;
				daPos += getSectionBeats(i) * (1000 * 60 / daBPM);
			}
		}
		return daPos;
	}
	override function update(elapsed:Float)
	{
		curStep = recalculateSteps();
		if(FlxG.sound.music.time < 0) { FlxG.sound.music.pause(); FlxG.sound.music.time = 0; }
		else if(FlxG.sound.music.time > FlxG.sound.music.length) { FlxG.sound.music.pause(); FlxG.sound.music.time = 0; changeSection(); }
		Conductor.songPosition = FlxG.sound.music.time;
		_song.song = UI_songTitle.text;
		strumLineUpdateY();
		for (i in 0...strumLineNotes.length) strumLineNotes.members[i].y = strumLine.y;
		FlxG.mouse.visible = true;
		camPos.y = strumLine.y;
		if(!disableAutoScrolling.checked) {
			if (Math.ceil(strumLine.y) >= gridBG.height) { if (_song.notes[curSec + 1] == null) addSection(); changeSection(curSec + 1, false); }
			else if(strumLine.y < -10) changeSection(curSec - 1, false);
		}
		if (FlxG.mouse.justPressed) {
			if (FlxG.mouse.overlaps(curRenderedNotes)) {
				curRenderedNotes.forEachAlive(function(note:Note) { if (FlxG.mouse.overlaps(note)) { if (FlxG.keys.pressed.CONTROL) selectNote(note); else deleteNote(note); } });
			} else if (FlxG.mouse.x > gridBG.x && FlxG.mouse.x < gridBG.x + gridBG.width && FlxG.mouse.y > gridBG.y && FlxG.mouse.y < gridBG.y + (GRID_SIZE * getSectionBeats() * 4 * zoomList[curZoom])) {
				addNote();
			}
		}
		if (FlxG.mouse.x > gridBG.x && FlxG.mouse.x < gridBG.x + gridBG.width && FlxG.mouse.y > gridBG.y && FlxG.mouse.y < gridBG.y + (GRID_SIZE * getSectionBeats() * 4 * zoomList[curZoom])) {
			dummyArrow.visible = true;
			dummyArrow.x = Math.floor(FlxG.mouse.x / GRID_SIZE) * GRID_SIZE;
			if (FlxG.keys.pressed.SHIFT) dummyArrow.y = FlxG.mouse.y;
			else { var gridmult = GRID_SIZE / (quantization / 16); dummyArrow.y = Math.floor(FlxG.mouse.y / gridmult) * gridmult; }
		} else dummyArrow.visible = false;
		var blockInput:Bool = false;
		for (inputText in blockPressWhileTypingOn) if(inputText.hasFocus) { ClientPrefs.toggleVolumeKeys(false); blockInput = true; break; }
		if(!blockInput) {
			ClientPrefs.toggleVolumeKeys(true);
			if (FlxG.keys.justPressed.ENTER) {
				autosaveSong();
				FlxG.mouse.visible = false;
				PlayState.SONG = _song;
				FlxG.sound.music.stop();
				if(vocals != null) vocals.stop();
				if(opponentVocals != null) opponentVocals.stop();
				StageData.loadDirectory(_song);
				LoadingState.loadAndSwitchState(new PlayState());
			}
			if(curSelectedNote != null && curSelectedNote[1] > -1) {
				if (FlxG.keys.justPressed.E) changeNoteSustain(Conductor.stepCrochet);
				if (FlxG.keys.justPressed.Q) changeNoteSustain(-Conductor.stepCrochet);
			}
			if(FlxG.keys.justPressed.Z && curZoom > 0) { --curZoom; updateZoom(); }
			if(FlxG.keys.justPressed.X && curZoom < zoomList.length-1) { curZoom++; updateZoom(); }
			if (FlxG.keys.justPressed.SPACE) {
				if (FlxG.sound.music.playing) { FlxG.sound.music.pause(); if(vocals != null) vocals.pause(); if(opponentVocals != null) opponentVocals.pause(); }
				else { if(vocals != null) { vocals.play(); vocals.pause(); vocals.time = FlxG.sound.music.time; vocals.play(); } if(opponentVocals != null) { opponentVocals.play(); opponentVocals.pause(); opponentVocals.time = FlxG.sound.music.time; opponentVocals.play(); } FlxG.sound.music.play(); }
			}
			if (FlxG.keys.pressed.W || FlxG.keys.pressed.S) {
				FlxG.sound.music.pause();
				var daTime:Float = 700 * FlxG.elapsed * (FlxG.keys.pressed.SHIFT ? 4 : 1);
				if (FlxG.keys.pressed.W) FlxG.sound.music.time -= daTime; else FlxG.sound.music.time += daTime;
				if(vocals != null) { vocals.pause(); vocals.time = FlxG.sound.music.time; }
				if(opponentVocals != null) { opponentVocals.pause(); opponentVocals.time = FlxG.sound.music.time; }
			}
			if (FlxG.keys.justPressed.RIGHT) { curQuant++; if(curQuant > quantizations.length-1) curQuant = 0; quantization = quantizations[curQuant]; }
			if (FlxG.keys.justPressed.LEFT) { curQuant--; if(curQuant < 0) curQuant = quantizations.length-1; quantization = quantizations[curQuant]; }
			quant.animation.play('q', true, false, curQuant);
			var shiftThing:Int = FlxG.keys.pressed.SHIFT ? 4 : 1;
			if (FlxG.keys.justPressed.D) changeSection(curSec + shiftThing);
			if (FlxG.keys.justPressed.A) { if(curSec <= 0) changeSection(_song.notes.length - 1); else changeSection(curSec - shiftThing); }
		}
		bpmTxt.text = Std.string(FlxMath.roundDecimal(Conductor.songPosition / 1000, 2)) + " / " + Std.string(FlxMath.roundDecimal(FlxG.sound.music.length / 1000, 2)) + "\nSection: " + curSec + "\nBeat: " + curBeat + "\nStep: " + curStep + "\nBeat Snap: " + quantization + "th";
		super.update(elapsed);
	}
	function updateZoom() {
		var daZoom:Float = zoomList[curZoom];
		zoomTxt.text = 'Zoom: ' + daZoom + 'x';
		reloadGridLayer();
	}
	var lastSecBeats:Float = 0;
	var lastSecBeatsNext:Float = 0;
	var columns:Int = 9;
	function reloadGridLayer() {
		columns = (_song.keyCount * 2) + 1;
		gridLayer.clear();
		gridBG = FlxGridOverlay.create(1, 1, columns, Std.int(getSectionBeats() * 4 * zoomList[curZoom]));
		gridBG.antialiasing = false;
		gridBG.scale.set(GRID_SIZE, GRID_SIZE);
		gridBG.updateHitbox();
		var leHeight:Int = Std.int(gridBG.height);
		nextGridBG = new FlxSprite().makeGraphic(1, 1, FlxColor.TRANSPARENT);
		gridLayer.add(nextGridBG);
		gridLayer.add(gridBG);
		var gridBlackLine:FlxSprite = new FlxSprite(gridBG.x + gridBG.width - (GRID_SIZE * _song.keyCount)).makeGraphic(1, 1, FlxColor.BLACK);
		gridBlackLine.setGraphicSize(2, leHeight);
		gridBlackLine.updateHitbox();
		gridLayer.add(gridBlackLine);
		var gridBlackLine2:FlxSprite = new FlxSprite(gridBG.x + GRID_SIZE).makeGraphic(1, 1, FlxColor.BLACK);
		gridBlackLine2.setGraphicSize(2, leHeight);
		gridBlackLine2.updateHitbox();
		gridLayer.add(gridBlackLine2);
		updateGrid();
	}
	function strumLineUpdateY() {
		strumLine.y = getYfromStrum((Conductor.songPosition - sectionStartTime()) / zoomList[curZoom] % (Conductor.stepCrochet * 16)) / (getSectionBeats() / 4);
	}
	function updateWaveform() {}
	function updateGrid():Void {
		curRenderedNotes.clear();
		curRenderedSustains.clear();
		curRenderedNoteType.clear();
		nextRenderedNotes.clear();
		nextRenderedSustains.clear();
		if (_song.notes[curSec].changeBPM && _song.notes[curSec].bpm > 0) Conductor.bpm = _song.notes[curSec].bpm;
		else {
			var daBPM:Float = _song.bpm;
			for (i in 0...curSec) if (_song.notes[i].changeBPM) daBPM = _song.notes[i].bpm;
			Conductor.bpm = daBPM;
		}
		var sectionInfo:Array<Dynamic> = _song.notes[curSec].sectionNotes;
		for (i in sectionInfo) {
			var note:Note = setupNoteData(i, false);
			curRenderedNotes.add(note);
			if (note.sustainLength > 0) curRenderedSustains.add(setupSusNote(note));
		}
	}
	function setupNoteData(i:Array<Dynamic>, isNextSection:Bool):Note {
		var daNoteInfo = i[1];
		var daStrumTime = i[0];
		var daSus:Dynamic = i[2];
		var note:Note = new Note(daStrumTime, daNoteInfo % _song.keyCount, null, null, true);
		note.sustainLength = daSus;
		note.noteType = i[3];
		note.setGraphicSize(GRID_SIZE, GRID_SIZE);
		note.updateHitbox();
		note.x = Math.floor(daNoteInfo * GRID_SIZE) + GRID_SIZE;
		if (isNextSection && _song.notes[curSec].mustHitSection != _song.notes[curSec+1].mustHitSection) {
			if (daNoteInfo >= _song.keyCount) note.x -= GRID_SIZE * _song.keyCount;
			else note.x += GRID_SIZE * _song.keyCount;
		}
		var beats:Float = getSectionBeats(isNextSection ? 1 : 0);
		note.y = getYfromStrumNotes(daStrumTime - sectionStartTime(), beats);
		if(note.y < -150) note.y = -150;
		return note;
	}
	function setupSusNote(note:Note):FlxSprite {
		var height:Int = Math.floor(FlxMath.remapToRange(note.sustainLength, 0, Conductor.stepCrochet * 16, 0, GRID_SIZE * 16 * zoomList[curZoom]) + (GRID_SIZE * zoomList[curZoom]) - GRID_SIZE / 2);
		var minHeight:Int = Std.int((GRID_SIZE * zoomList[curZoom] / 2) + GRID_SIZE / 2);
		if(height < minHeight) height = minHeight;
		if(height < 1) height = 1;
		var spr:FlxSprite = new FlxSprite(note.x + (GRID_SIZE * 0.5) - 4, note.y + GRID_SIZE / 2).makeGraphic(8, height);
		return spr;
	}
	private function addSection(sectionBeats:Float = 4):Void {
		var sec:SwagSection = { sectionBeats: sectionBeats, bpm: _song.bpm, changeBPM: false, mustHitSection: true, gfSection: false, sectionNotes: [], altAnim: false };
		_song.notes.push(sec);
	}
	function selectNote(note:Note):Void {
		var noteDataToCheck:Int = note.noteData;
		if(noteDataToCheck > -1 && note.mustPress != _song.notes[curSec].mustHitSection) noteDataToCheck += _song.keyCount;
		for (i in _song.notes[curSec].sectionNotes) {
			if (i != curSelectedNote && i.length > 2 && i[0] == note.strumTime && i[1] == noteDataToCheck) {
				curSelectedNote = i;
				break;
			}
		}
		updateGrid();
		updateNoteUI();
	}
	function deleteNote(note:Note):Void {
		var noteDataToCheck:Int = note.noteData;
		if(noteDataToCheck > -1 && note.mustPress != _song.notes[curSec].mustHitSection) noteDataToCheck += _song.keyCount;
		for (i in _song.notes[curSec].sectionNotes) {
			if (i[0] == note.strumTime && i[1] == noteDataToCheck) {
				if(i == curSelectedNote) curSelectedNote = null;
				_song.notes[curSec].sectionNotes.remove(i);
				break;
			}
		}
		updateGrid();
		updateNoteUI();
	}
	function clearEvents():Void { _song.events = []; updateGrid(); }
	private function addNote():Void {
		var noteStrum = getStrumTime(dummyArrow.y * (getSectionBeats() / 4)) + sectionStartTime();
		var noteData = Math.floor((FlxG.mouse.x - GRID_SIZE) / GRID_SIZE);
		var noteSus = 0;
		if(noteData > -1) _song.notes[curSec].sectionNotes.push([noteStrum, noteData, noteSus, curNoteTypes[currentType]]);
		else _song.events.push([noteStrum, [[eventStuff[Std.parseInt(eventDropDown.selectedId)][0], value1InputText.text, value2InputText.text]]]);
		curSelectedNote = _song.notes[curSec].sectionNotes[_song.notes[curSec].sectionNotes.length - 1];
		updateGrid();
		updateNoteUI();
	}
	function getStrumTime(yPos:Float, doZoomCalc:Bool = true):Float {
		var leZoom:Float = doZoomCalc ? zoomList[curZoom] : 1;
		return FlxMath.remapToRange(yPos, gridBG.y, gridBG.y + (GRID_SIZE * 16 * leZoom), 0, 16 * Conductor.stepCrochet);
	}
	function getYfromStrum(strumTime:Float, doZoomCalc:Bool = true):Float {
		var leZoom:Float = doZoomCalc ? zoomList[curZoom] : 1;
		return FlxMath.remapToRange(strumTime, 0, 16 * Conductor.stepCrochet, gridBG.y, gridBG.y + (GRID_SIZE * 16 * leZoom));
	}
	function getYfromStrumNotes(strumTime:Float, beats:Float):Float {
		var value:Float = strumTime / (beats * 4 * Conductor.stepCrochet);
		return GRID_SIZE * beats * 4 * zoomList[curZoom] * value + gridBG.y;
	}
	function updateHeads():Void {
		if (_song.notes[curSec].mustHitSection) { leftIcon.changeIcon(_song.player1); rightIcon.changeIcon(_song.player2); }
		else { leftIcon.changeIcon(_song.player2); rightIcon.changeIcon(_song.player1); }
	}
	function updateNoteUI():Void {
		if (curSelectedNote != null) {
			if(curSelectedNote[2] != null) {
				stepperSusLength.value = curSelectedNote[2];
				if(curSelectedNote[3] != null) {
					currentType = curNoteTypes.indexOf(curSelectedNote[3]);
					if(currentType <= 0) noteTypeDropDown.selectedLabel = '';
					else noteTypeDropDown.selectedLabel = currentType + '. ' + curSelectedNote[3];
				}
			} else {
				eventDropDown.selectedLabel = curSelectedNote[1][curEventSelected][0];
				value1InputText.text = curSelectedNote[1][curEventSelected][1];
				value2InputText.text = curSelectedNote[1][curEventSelected][2];
			}
			strumTimeInputText.text = '' + curSelectedNote[0];
		}
	}
	function changeNoteSustain(value:Float):Void {
		if (curSelectedNote != null && curSelectedNote[2] != null) {
			curSelectedNote[2] += value;
			curSelectedNote[2] = Math.max(curSelectedNote[2], 0);
		}
		updateNoteUI();
		updateGrid();
	}
	function recalculateSteps(add:Float = 0):Int {
		var lastChange:BPMChangeEvent = { stepTime: 0, songTime: 0, bpm: 0 };
		for (i in 0...Conductor.bpmChangeMap.length) if (FlxG.sound.music.time > Conductor.bpmChangeMap[i].songTime) lastChange = Conductor.bpmChangeMap[i];
		curStep = lastChange.stepTime + Math.floor((FlxG.sound.music.time - lastChange.songTime + add) / Conductor.stepCrochet);
		updateBeat();
		return curStep;
	}
	function resetSection(songBeginning:Bool = false):Void {
		updateGrid();
		FlxG.sound.music.pause();
		FlxG.sound.music.time = sectionStartTime();
		if (songBeginning) { FlxG.sound.music.time = 0; curSec = 0; }
		if(vocals != null) { vocals.pause(); vocals.time = FlxG.sound.music.time; }
		if(opponentVocals != null) { opponentVocals.pause(); opponentVocals.time = FlxG.sound.music.time; }
		updateCurStep();
		updateGrid();
		updateSectionUI();
		updateWaveform();
	}
	function changeSection(sec:Int = 0, ?updateMusic:Bool = true):Void {
		if (_song.notes[sec] != null) {
			curSec = sec;
			if (updateMusic) {
				FlxG.sound.music.pause();
				FlxG.sound.music.time = sectionStartTime();
				if(vocals != null) { vocals.pause(); vocals.time = FlxG.sound.music.time; }
				if(opponentVocals != null) { opponentVocals.pause(); opponentVocals.time = FlxG.sound.music.time; }
				updateCurStep();
			}
			updateGrid();
			updateSectionUI();
		} else changeSection();
		Conductor.songPosition = FlxG.sound.music.time;
		updateWaveform();
	}
	function updateSectionUI():Void {
		var sec = _song.notes[curSec];
		stepperBeats.value = getSectionBeats();
		check_mustHitSection.checked = sec.mustHitSection;
		check_gfSection.checked = sec.gfSection;
		check_altAnim.checked = sec.altAnim;
		check_changeBPM.checked = sec.changeBPM;
		stepperSectionBPM.value = sec.bpm;
		updateHeads();
	}
	function updateJsonData():Void {
		for (i in 1...4) {
			var note:Array<Dynamic> = _song.notes[curSec].sectionNotes[i];
			if(note != null && note[1] < 0) { _song.events.push([note[0], [[note[2], note[3], note[4]]]]); _song.notes[curSec].sectionNotes.remove(note); }
		}
	}
	function loadJson(song:String):Void {
		PlayState.SONG = Song.loadFromJson(song.toLowerCase(), song.toLowerCase());
		MusicBeatState.resetState();
	}
	function autosaveSong():Void {
		FlxG.save.data.autosave = haxe.Json.stringify({ "song": _song });
		FlxG.save.flush();
	}
	private function saveLevel() {
		if(_song.events != null && _song.events.length > 1) _song.events.sort(sortByTime);
		var json = { "song": _song };
		var data:String = haxe.Json.stringify(json, "\t");
		if ((data != null) && (data.length > 0)) {
			_file = new FileReference();
			_file.save(data.trim(), Paths.formatToSongPath(_song.song) + ".json");
		}
	}
	private function saveEvents() {
		if(_song.events != null && _song.events.length > 1) _song.events.sort(sortByTime);
		var eventsSong:Dynamic = { events: _song.events };
		var json = { "song": eventsSong };
		var data:String = haxe.Json.stringify(json, "\t");
		if ((data != null) && (data.length > 0)) {
			_file = new FileReference();
			_file.save(data.trim(), "events.json");
		}
	}
	function sortByTime(Obj1:Array<Dynamic>, Obj2:Array<Dynamic>):Int { return FlxSort.byValues(FlxSort.ASCENDING, Obj1[0], Obj2[0]); }
	function getSectionBeats(?section:Null<Int> = null) {
		if (section == null) section = curSec;
		var val:Null<Float> = null;
		if(_song.notes[section] != null) val = _song.notes[section].sectionBeats;
		return val != null ? val : 4;
	}
}
class AttachedFlxText extends FlxText {
	public var sprTracker:FlxSprite;
	public var xAdd:Float = 0;
	public var yAdd:Float = 0;
	public function new(X:Float = 0, Y:Float = 0, FieldWidth:Float = 0, ?Text:String, Size:Int = 8, EmbeddedFont:Bool = true) {
		super(X, Y, FieldWidth, Text, Size, EmbeddedFont);
	}
	override function update(elapsed:Float) {
		super.update(elapsed);
		if (sprTracker != null) setPosition(sprTracker.x + xAdd, sprTracker.y + yAdd);
	}
}
