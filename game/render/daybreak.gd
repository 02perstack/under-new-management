extends RefCounted
## A screen-printed industrial sunrise. Rasterised once when the shell opens.
static var cached: Texture2D

static func morning() -> Texture2D:
	if cached!=null: return cached
	var art="""<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1200" viewBox="0 0 1600 1000">
<defs>
<linearGradient id="dawn" x2="0" y2="1"><stop stop-color="#64b9ba"/><stop offset=".49" stop-color="#ffe0a0"/><stop offset="1" stop-color="#f58a4d"/></linearGradient>
<linearGradient id="wall" x2="0" y2="1"><stop stop-color="#fff3cf"/><stop offset="1" stop-color="#e9ac6e"/></linearGradient>
</defs>
<rect width="1600" height="1000" fill="url(#dawn)"/>
<circle cx="1170" cy="330" r="241" fill="#ffdb78"/><circle cx="1170" cy="330" r="214" fill="#fff1af"/>
<g fill="#fff4d3"><path d="M0 226H740Q724 199 655 200Q610 132 531 174Q468 86 348 153Q237 119 174 186L0 183Z"/>
<path d="M1310 215H1600V95Q1550 74 1490 162Q1418 135 1390 191Z"/>
<path d="M672 302H1090Q1082 285 1008 284Q972 232 916 260Q842 181 769 270Q695 266 672 302Z"/></g>
<path fill="#86aaa0" d="M0 446L145 330 316 423 533 353 681 432 924 342 1120 442 1341 318 1462 374 1600 270V690H0Z"/>
<path fill="#497f79" d="M0 545L280 393 733 508 953 451 1329 499 1600 382V790H0Z"/>
<path fill="#28585a" d="M0 606L525 566 830 641 1600 517V1000H0Z"/>
<path fill="#dda465" d="M0 806L1600 689V1000H0Z"/>
<path fill="#edc589" d="M343 862L1294 722 1600 736V807L1011 909Z"/>
<path fill="#43716a" d="M0 872L672 852 1051 925 1600 839V1000H0Z"/>
<g stroke="#24505a" fill="none" stroke-width="5" stroke-linecap="round"><path d="M965 145q15 -2 24 11q4 -14 21 -17M1011 101q13 -3 20 7q3 -10 16 -14M886 183q12 -1 19 8q4 -11 15 -13"/></g>
<g stroke="#193f40" stroke-width="7" stroke-linejoin="round">
<path fill="#cf5532" d="M1331 492L1358 196H1417L1437 485Z"/>
<path fill="#fff2cd" stroke="none" d="M1351 296L1355 244H1416L1421 296Z"/>
<path fill="#ef7845" d="M1344 205V178H1429V205Z"/>
<path fill="#fff4d5" stroke="none" d="M1381 154Q1373 119 1413 112Q1417 62 1476 79Q1536 4 1600 39V86Q1559 75 1538 109Q1490 139 1467 112Q1447 142 1424 134Z"/>
<path fill="#a4472e" d="M838 473L723 535V797L838 769Z"/>
<path fill="url(#wall)" d="M831 474L1045 357V468L1252 347V457L1468 337V739L831 783Z"/>
<path fill="#1e5353" d="M814 464L1055 333V363L814 493ZM1045 448L1263 323V355L1045 479ZM1252 437L1480 313V344L1252 469Z"/>
<path fill="#237c79" d="M831 681L1468 631V740L831 785Z"/>
<path fill="#16343b" d="M1055 536L1299 517V751L1055 769Z"/>
</g>"""
	for j in 3:
		var x=857+j*211
		var y=494-j*12
		art+='<g transform="translate(%d %d) skewY(-4)"><rect width="160" height="73" fill="#163f43"/>'%[x,y]
		for i in 5:
			art+='<rect x="%d" y="6" width="25" height="59" fill="%s"/>'%[5+i*31,"#ffc867" if (i+j)%3 else "#ffefad"]
		art+='<path d="M0 34H160" stroke="#163f43" stroke-width="5"/></g>'
	for x in [862,1325]:
		art+='<g transform="translate(%d %d) skewY(-4)"><rect width="120" height="74" fill="#20494b"/>'%[x,598 if x==862 else 563]
		for i in 4:
			art+='<rect x="%d" y="6" width="24" height="60" fill="#74b7ab"/>'%(5+29*i)
		art+='</g>'
	art+="""
<path d="M1037 585L1316 566V595L1037 615Z" stroke="#173f42" fill="#e56136" stroke-width="7"/>
<path d="M1080 735V630L1269 617V731Z" fill="#346965"/>
<path d="M1086 637L1134 633V681L1086 685ZM1142 633L1190 629V677L1142 681ZM1198 629L1258 625V673L1198 677Z" fill="#ffb745"/>
<path d="M1122 759L1240 748 1441 844 1210 879Z" fill="#fff0ab" opacity=".54"/>
<g stroke="#193d40" stroke-width="6" stroke-linejoin="round">
<path d="M997 779L1146 768 1206 787 1016 806Z" fill="#764734" stroke="none"/>
<path d="M1015 735V652L1112 659V761L1015 773Z" fill="#e7a25e"/>
<path d="M1015 652L1059 635 1157 644 1112 659Z" fill="#ffda8c"/>
<path d="M1112 659L1157 644V747L1112 761Z" fill="#b76639"/>
<path d="M1062 656V696" stroke="#fff0c4" stroke-width="21"/>
<path d="M1250 800L1512 773 1596 819 1313 859Z" fill="#795a44" stroke="none"/>
<path d="M1352 763L1368 640L1450 634L1491 770Z" fill="#f1a638"/>
<path d="M1377 656L1438 651 1456 707 1370 712Z" fill="#245356"/>
<path d="M1311 746L1364 721 1501 714 1540 742V789L1310 812Z" fill="#fbb739"/>
<path d="M1310 750L1442 744V796L1310 812Z" fill="#ec6c32"/>
<path d="M1320 801L1305 608 1283 611 1298 805 1171 818 1173 830 1321 814Z" fill="#386168"/>
<path d="M1455 756L1517 750M1455 769L1517 763" fill="none"/>
</g>"""
	for x in [1360,1494]:
		art+='<circle cx="%d" cy="%d" r="36" fill="#17373b"/><circle cx="%d" cy="%d" r="17" fill="#fae1a5"/>'%[x,799 if x==1360 else 785,x,799 if x==1360 else 785]
	for i in range(12):
		var x=35+i*74
		art+='<g transform="translate(%d %d)"><path d="M-39 0L0 -160 39 0Z" fill="#174d4d"/><path d="M0 -160V0H39Z" fill="#286860"/></g>'%[x,808+(i*17)%43]
	# Two colleagues at shift handover, with a job sheet between them.
	art+="""<g stroke="#16373b" stroke-width="6" stroke-linejoin="round" stroke-linecap="round">
<path d="M740 874L926 832 1103 871 887 917Z" fill="#905538" stroke="none" opacity=".6"/>
<path d="M812 764L808 852 779 870H825L846 791 862 856H904L886 840 879 767Z" fill="#194955"/>
<path d="M936 782L933 846 909 866H955L969 801 983 866H1022L1003 849 1001 776Z" fill="#173f49"/>
<path fill="#ed7331" d="M803 775L812 682Q815 659 851 658Q889 658 896 698L885 778Z"/>
<path d="M821 675L825 747M868 673L862 751M810 738L885 739" stroke="#ffd983" stroke-width="10"/>
<path fill="#2d8482" d="M928 786L929 710Q931 686 968 686Q1002 681 1011 724L1008 786Z"/>
<path d="M956 697L961 780M935 737L1005 735" stroke="#9fd4ba" stroke-width="8"/>
<path d="M835 702L850 737 904 719M994 720L971 753 925 736" fill="none" stroke-width="26"/>
<path d="M835 702L850 737 904 719" stroke="#ef924b" stroke-width="15" fill="none"/>
<path d="M994 720L971 753 925 736" stroke="#57ab98" stroke-width="15" fill="none"/>
<path d="M878 695L921 686 937 735 895 746Z" fill="#fff0cf"/>
<path d="M895 707L916 702M899 718L919 713" stroke-width="3"/>
<circle cx="856" cy="627" r="39" fill="#a85f40"/><circle cx="959" cy="653" r="37" fill="#f4b77c"/>
<path d="M818 637Q790 576 848 572Q884 568 891 603L838 606 836 634Z" fill="#16383d"/>
<path d="M811 603Q817 555 852 559Q888 559 893 599L903 603V612H805V603Z" fill="#ffb031"/>
<path d="M848 561V588" stroke="#ffe091" stroke-width="8"/>
<path d="M920 651Q911 605 959 603Q1006 604 997 641L983 674 968 630Q953 648 920 651Z" fill="#783e2d"/>
<path d="M916 634L906 626 920 621Q936 588 964 589Q1002 598 1000 630Z" fill="#f6d55d"/>
<path d="M882 627V630M938 655V658M864 643Q871 650 879 643M944 671Q952 677 959 669" fill="none" stroke-width="5"/>
</g>"""
	for i in range(22):
		art+='<circle cx="%d" cy="%d" r="%d" fill="%s"/>'%[i*83,994-(i*13)%44,58+(i*7)%33,"#143d40" if i%3 else "#225456"]
	art+='</svg>'
	var image=Image.new()
	if image.load_svg_from_string(art)!=OK: return null
	cached=ImageTexture.create_from_image(image)
	return cached
