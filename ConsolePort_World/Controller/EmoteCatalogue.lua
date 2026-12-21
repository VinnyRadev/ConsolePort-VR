-- Directed signatures from the two reviewed EmotesTextData profiles. Relationship
-- 1 only. Ambiguous forms removed. Load just this locale and never inspect chat.
local env,db=CPAPI.GetEnv(...)
if not (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) then return end
local forever=CPAPI.IsCamelotVersion
local lang=GetLocale()
if lang=='enGB' then lang='enUS' end
local forms={}

if forever and lang=='deDE' then forms={
 ["%s begrüßt Euch herzlich."]=32,
 ["%s begrüßt Euch mit einem herzlichen Hallo!"]=32,
 ["%s bejubelt Euch."]=6,
 ["%s dankt Euch."]=160,
 ["%s erzählt Euch einen Witz."]=42,
 ["%s findet, Ihr seid der Sohn eines mutterlosen Ogers."]=44,
 ["%s fleht Euch an. Wie erbärmlich!"]=46,
 ["%s fordert Euch zu einem Duell heraus."]=43,
 ["%s gratuliert Euch."]=8,
 ["%s grüßt Euch voller Respekt."]=5,
 ["%s haucht Euch einen Kuss zu."]=10,
 ["%s heult sich an Eurer Schulter aus."]=39,
 ["%s klatscht aufgeregt für Euch in die Hände."]=38,
 ["%s kniet vor Euch."]=34,
 ["%s lacht Euch aus."]=35,
 ["%s lobt Euch für Eure gute Arbeit."]=13,
 ["%s lächelt Euch an."]=36,
 ["%s macht sich über Eure Dummheit lustig."]=45,
 ["%s nickt Euch zu."]=159,
 ["%s tanzt mit Euch."]=11,
 ["%s tröstet Euch."]=49,
 ["%s umarmt Euch."]=7,
 ["%s verbeugt sich vor Euch."]=4,
 ["%s winkt Euch zu."]=3,
 ["%s winkt Euch zum Abschied. Lebt wohl!"]=33,
 ["%s zeigt auf Euch."]=47,
 ["%s zwinkert euch verschmitzt zu."]=37,
 ["%s überschüttet Euch mit Lob."]=48,
} end
if forever and lang=='enUS' then forms={
 ["%s begs you.  How pathetic."]=46,
 ["%s blows you a kiss."]=10,
 ["%s bows before you."]=4,
 ["%s challenges you to a duel."]=43,
 ["%s cheers at you."]=6,
 ["%s claps excitedly for you."]=38,
 ["%s comforts you."]=49,
 ["%s commends you on a job well done."]=13,
 ["%s congratulates you."]=8,
 ["%s cries on your shoulder."]=39,
 ["%s dances with you."]=11,
 ["%s flirts with you."]=41,
 ["%s greets you warmly."]=32,
 ["%s greets you with a hearty hello!"]=32,
 ["%s hugs you."]=7,
 ["%s kneels before you."]=34,
 ["%s laughs at you."]=35,
 ["%s lavishes praise upon you."]=48,
 ["%s mocks your foolishness."]=45,
 ["%s nods at you."]=159,
 ["%s points at you."]=47,
 ["%s salutes you with respect."]=5,
 ["%s smiles at you."]=36,
 ["%s tells you a joke."]=42,
 ["%s thanks you."]=160,
 ["%s thinks you are the son of a motherless ogre."]=44,
 ["%s waves at you."]=3,
 ["%s waves goodbye to you.  Farewell!"]=33,
 ["%s winks slyly at you."]=37,
} end
if forever and lang=='esES' then forms={
 ["%s baila contigo."]=11,
 ["%s cree que eres un hijo de ogra."]=44,
 ["%s elogia tu buen trabajo."]=13,
 ["%s flirtea contigo."]=41,
 ["%s hace una reverencia ante ti."]=4,
 ["%s llora en tu hombro."]=39,
 ["%s se arrodilla ante ti."]=34,
 ["%s se burla de tu insensatez."]=45,
 ["%s se despide de ti. ¡Hasta luego!"]=33,
 ["%s siente admiración por ti."]=48,
 ["%s te abraza."]=7,
 ["%s te aplaude calurosamente."]=38,
 ["%s te consuela."]=49,
 ["%s te cuenta un chiste."]=42,
 ["%s te da el visto bueno."]=159,
 ["%s te da las gracias."]=160,
 ["%s te da ánimos."]=6,
 ["%s te felicita."]=8,
 ["%s te guiña un ojo con picardía."]=37,
 ["%s te reta a un duelo."]=43,
 ["%s te ruega. ¡Qué vergüenza!"]=46,
 ["%s te saluda calurosamente."]=32,
 ["%s te saluda con respeto."]=5,
 ["%s te señala."]=47,
 ["%s te sonríe."]=36,
 ["%s te tira un beso."]=10,
} end
if forever and lang=='esMX' then forms={
 ["%s asiente."]=159,
 ["%s baila contigo."]=11,
 ["%s cree que eres un hijo de ogra."]=44,
 ["%s elogia tu buen trabajo."]=13,
 ["%s flirtea contigo."]=41,
 ["%s llora en tu hombro."]=39,
 ["%s se arrodilla ante ti."]=34,
 ["%s se burla de tu insensatez."]=45,
 ["%s se despide con la mano de ti. ¡Hasta luego!"]=33,
 ["%s se inclina ante ti."]=4,
 ["%s siente admiración por ti."]=48,
 ["%s te abraza."]=7,
 ["%s te aplaude con emoción."]=38,
 ["%s te consuela."]=49,
 ["%s te cuenta un chiste."]=42,
 ["%s te da las gracias."]=160,
 ["%s te da ánimos."]=6,
 ["%s te dice hola cordialmente."]=32,
 ["%s te felicita."]=8,
 ["%s te guiña un ojo con picardía."]=37,
 ["%s te reta a un duelo."]=43,
 ["%s te ruega. Qué penoso."]=46,
 ["%s te saluda calurosamente."]=32,
 ["%s te saluda con la mano."]=3,
 ["%s te saluda con respeto."]=5,
 ["%s te señala."]=47,
 ["%s te sonríe."]=36,
 ["%s te tira un beso."]=10,
} end
if forever and lang=='frFR' then forms={
 ["%s danse avec vous."]=11,
 ["%s fait votre éloge."]=48,
 ["%s flirte avec vous."]=41,
 ["%s pense que vous êtes le fils d’un Ogre sans mère."]=44,
 ["%s pleure sur votre épaule."]=39,
 ["%s salue avec respect."]=5,
 ["%s se met à genoux devant vous."]=34,
 ["%s se moque de votre stupidité."]=45,
 ["%s se moque de vous."]=35,
 ["%s s’incline devant vous."]=4,
 ["%s vous accueille chaleureusement."]=32,
 ["%s vous applaudit chaleureusement."]=38,
 ["%s vous console."]=49,
 ["%s vous dit au revoir.  Adieu !"]=33,
 ["%s vous dit une blague."]=42,
 ["%s vous encourage."]=6,
 ["%s vous envoie un baiser."]=10,
 ["%s vous fait signe."]=3,
 ["%s vous fait un clin d'œil."]=37,
 ["%s vous félicite pour du bon travail."]=13,
 ["%s vous félicite."]=8,
 ["%s vous pointe du doigt."]=47,
 ["%s vous propose un duel."]=43,
 ["%s vous regarde en acquiesçant."]=159,
 ["%s vous remercie."]=160,
 ["%s vous salue chaleureusement !"]=32,
 ["%s vous serre dans ses bras."]=7,
 ["%s vous sourit."]=36,
 ["%s vous supplie.  Pitoyable !"]=46,
} end
if forever and lang=='koKR' then forms={
 ["%s가 당신과 신나게 춤을 춥니다."]=11,
 ["%s가 당신에게 감사해 합니다."]=160,
 ["%s가 당신에게 결투를 신청합니다."]=43,
 ["%s가 당신에게 경의를 표하며 경례합니다."]=5,
 ["%s가 당신에게 고개를 끄덕입니다."]=159,
 ["%s가 당신에게 무릎을 꿇습니다."]=34,
 ["%s가 당신에게 박수 갈채를 보냅니다."]=38,
 ["%s가 당신에게 손을 흔들며 인사합니다."]=3,
 ["%s가 당신에게 수줍게 고백합니다."]=41,
 ["%s가 당신에게 애교를 떱니다."]=32,
 ["%s가 당신에게 용기를 북돋아 줍니다!"]=6,
 ["%s가 당신에게 우스갯소리를 합니다."]=42,
 ["%s가 당신에게 윙크합니다."]=37,
 ["%s가 당신에게 자비를 베풀어달라고 간청합니다."]=46,
 ["%s가 당신에게 작별 인사를 합니다. \"다음에 봐요!\""]=33,
 ["%s가 당신에게 정중히 인사합니다."]=4,
 ["%s가 당신에게 찬사를 보냅니다."]=48,
 ["%s가 당신에게 키스를 보냅니다."]=10,
 ["%s가 당신을 껴안습니다."]=7,
 ["%s가 당신을 따뜻하게 맞이합니다."]=32,
 ["%s가 당신을 보며 미소를 짓습니다."]=36,
 ["%s가 당신을 보며 웃습니다."]=35,
 ["%s가 당신을 오우거라고 모욕합니다."]=44,
 ["%s가 당신을 위로합니다."]=49,
 ["%s가 당신을 축하해 줍니다."]=8,
 ["%s가 당신의 어깨에 기대어 엉엉 웁니다."]=39,
 ["%s가 당신의 어리석음을 조롱합니다."]=45,
 ["%s가 손을 들어 당신을 가리킵니다."]=47,
 ["%s가 잘 해주었다며 당신을 칭찬합니다."]=13,
 ["%s이 당신과 신나게 춤을 춥니다."]=11,
 ["%s이 당신에게 감사해 합니다."]=160,
 ["%s이 당신에게 결투를 신청합니다."]=43,
 ["%s이 당신에게 경의를 표하며 경례합니다."]=5,
 ["%s이 당신에게 고개를 끄덕입니다."]=159,
 ["%s이 당신에게 무릎을 꿇습니다."]=34,
 ["%s이 당신에게 박수 갈채를 보냅니다."]=38,
 ["%s이 당신에게 손을 흔들며 인사합니다."]=3,
 ["%s이 당신에게 수줍게 고백합니다."]=41,
 ["%s이 당신에게 애교를 떱니다."]=32,
 ["%s이 당신에게 용기를 북돋아 줍니다!"]=6,
 ["%s이 당신에게 우스갯소리를 합니다."]=42,
 ["%s이 당신에게 윙크합니다."]=37,
 ["%s이 당신에게 자비를 베풀어달라고 간청합니다."]=46,
 ["%s이 당신에게 작별 인사를 합니다. \"다음에 봐요!\""]=33,
 ["%s이 당신에게 정중히 인사합니다."]=4,
 ["%s이 당신에게 찬사를 보냅니다."]=48,
 ["%s이 당신에게 키스를 보냅니다."]=10,
 ["%s이 당신을 껴안습니다."]=7,
 ["%s이 당신을 따뜻하게 맞이합니다."]=32,
 ["%s이 당신을 보며 미소를 짓습니다."]=36,
 ["%s이 당신을 보며 웃습니다."]=35,
 ["%s이 당신을 오우거라고 모욕합니다."]=44,
 ["%s이 당신을 위로합니다."]=49,
 ["%s이 당신을 축하해 줍니다."]=8,
 ["%s이 당신의 어깨에 기대어 엉엉 웁니다."]=39,
 ["%s이 당신의 어리석음을 조롱합니다."]=45,
 ["%s이 손을 들어 당신을 가리킵니다."]=47,
 ["%s이 잘 해주었다며 당신을 칭찬합니다."]=13,
} end
if forever and lang=='ptBR' then forms={
 ["%s abraça você."]=7,
 ["%s acena com a cabeça para você."]=159,
 ["%s acena para você."]=3,
 ["%s acena para você. Adeus!"]=33,
 ["%s acha que você é cria de uma ronquifuça."]=44,
 ["%s aponta para você."]=47,
 ["%s bate palmas com empolgação para você."]=38,
 ["%s chora no seu ombro."]=39,
 ["%s conforta você."]=49,
 ["%s conta uma piada para você."]=42,
 ["%s cumprimenta você calorosamente."]=32,
 ["%s dança com você."]=11,
 ["%s desafia você para um duelo."]=43,
 ["%s dá os parabéns a você."]=8,
 ["%s enaltece você generosamente."]=48,
 ["%s enaltece você pelo trabalho bem feito."]=13,
 ["%s flerta com você."]=41,
 ["%s implora a você. Que patético..."]=46,
 ["%s lhe agradece."]=160,
 ["%s pisca para você com segundas intenções."]=37,
 ["%s ri de você."]=35,
 ["%s saúda você com respeito."]=5,
 ["%s saúda você com um oi afetuoso!"]=32,
 ["%s se ajoelha diante de você."]=34,
 ["%s se curva ante você."]=4,
 ["%s sopra um beijo para você."]=10,
 ["%s sorri para você."]=36,
 ["%s vibra com você."]=6,
 ["%s zomba da sua idiotice."]=45,
} end
if forever and lang=='ruRU' then forms={
 ["%s благодарит вас за хорошую работу."]=13,
 ["%s благодарит вас."]=160,
 ["%s воодушевленно аплодирует вам."]=38,
 ["%s восхваляет вас."]=48,
 ["%s вызывает вас на дуэль."]=43,
 ["%s думает, что вы – отродье пьяного огра."]=44,
 ["%s кивает вам."]=159,
 ["%s кланяется вам."]=4,
 ["%s крепко обнимает вас."]=7,
 ["%s машет вам рукой на прощание."]=33,
 ["%s машет вам рукой."]=3,
 ["%s поздравляет вас."]=8,
 ["%s показывает на вас."]=47,
 ["%s посылает вам воздушный поцелуй."]=10,
 ["%s почтительно отдает вам честь."]=5,
 ["%s преклоняет колени перед вами."]=34,
 ["%s радуется вашим успехам."]=6,
 ["%s рассказывает вам анекдот."]=42,
 ["%s рыдает у вас на плече."]=39,
 ["%s с мольбой смотрит на вас. Выглядит жалко."]=46,
 ["%s сердечно приветствует вас!"]=32,
 ["%s смеется над вами."]=35,
 ["%s смеется над вашей глупостью."]=45,
 ["%s танцует с вами."]=11,
 ["%s тепло вас приветствует."]=32,
 ["%s улыбается вам."]=36,
 ["%s утешает вас."]=49,
 ["%s флиртует с вами."]=41,
 ["%s хитро подмигивает вам."]=37,
} end
if forever and lang=='zhCN' then forms={
 ["%s为你而欢呼。"]=6,
 ["%s向你挥手告别。再见！"]=33,
 ["%s向你挥手致意。"]=3,
 ["%s向你表示祝贺。"]=8,
 ["%s向你鞠躬。"]=4,
 ["%s嘲笑你的愚蠢。"]=45,
 ["%s在你面前跪下。"]=34,
 ["%s在和你跳舞。"]=11,
 ["%s在嘲笑你。"]=35,
 ["%s在祈求你。好可怜啊。"]=46,
 ["%s安慰你。"]=49,
 ["%s对于你大加赞赏。"]=48,
 ["%s对你发出了决斗挑战。"]=43,
 ["%s对你点了点头。"]=159,
 ["%s对你表示感谢。"]=160,
 ["%s对你调情。"]=41,
 ["%s对你露出了微笑。"]=36,
 ["%s拥抱了你。"]=7,
 ["%s指着你。"]=47,
 ["%s满怀敬意地向你致礼。"]=5,
 ["%s激动地为你鼓掌。"]=38,
 ["%s热情问候你。"]=32,
 ["%s真心地向你表示问候。"]=32,
 ["%s神秘地朝你眨了眨眼。"]=37,
 ["%s给了你一个飞吻。"]=10,
 ["%s给你讲了一个笑话。"]=42,
 ["%s认为你是个没有教养的家伙。"]=44,
 ["%s赞扬你的工作完成得很出色。"]=13,
 ["%s靠在你的肩膀上泣不成声。"]=39,
} end
if forever and lang=='zhTW' then forms={
 ["%s倚靠在你的肩膀上泣不成聲。"]=39,
 ["%s向你揮手告別。再見！"]=33,
 ["%s向你揮手致意。"]=3,
 ["%s向你發出決鬥要求。"]=43,
 ["%s向你表示祝賀。"]=8,
 ["%s向你鞠躬。"]=4,
 ["%s嘲笑你的愚蠢。"]=45,
 ["%s在你面前跪下。"]=34,
 ["%s在和你跳舞。"]=11,
 ["%s在嘲笑你。"]=35,
 ["%s在祈求你。好可憐啊。"]=46,
 ["%s安慰你。"]=49,
 ["%s對你表示感謝。"]=160,
 ["%s對你調情。"]=41,
 ["%s對你露出了微笑。"]=36,
 ["%s對你點了點頭。"]=159,
 ["%s對於你大加讚賞。"]=48,
 ["%s指著你。"]=47,
 ["%s擁抱你。"]=7,
 ["%s滿懷敬意地向你致敬。"]=5,
 ["%s激動地為你鼓掌。"]=38,
 ["%s為你而歡呼。"]=6,
 ["%s熱情問候你。"]=32,
 ["%s真心地向你表示問候。"]=32,
 ["%s神秘地朝你眨了眨眼。"]=37,
 ["%s給了你一個飛吻。"]=10,
 ["%s給你講了一個笑話。"]=42,
 ["%s認為你是個沒有教養的傢伙。"]=44,
 ["%s讚揚你的工作完成得很出色。"]=13,
} end
if not forever and lang=='deDE' then forms={
 ["%s begrüßt Euch herzlich."]=32,
 ["%s begrüßt Euch mit einem herzlichen Hallo!"]=32,
 ["%s bejubelt Euch."]=6,
 ["%s dankt Euch."]=160,
 ["%s erzählt Euch einen Witz."]=42,
 ["%s findet, Ihr seid die Ausgeburt eines mutterlosen Ogers."]=44,
 ["%s fleht Euch an. Wie erbärmlich!"]=46,
 ["%s fordert Euch zu einem Duell heraus."]=43,
 ["%s gratuliert Euch."]=8,
 ["%s grüßt Euch voller Respekt."]=5,
 ["%s haucht Euch einen Kuss zu."]=10,
 ["%s heult sich an Eurer Schulter aus."]=39,
 ["%s klatscht aufgeregt für Euch in die Hände."]=38,
 ["%s kniet vor Euch."]=34,
 ["%s lacht über Euch."]=35,
 ["%s lobt Euch für Eure gute Arbeit."]=13,
 ["%s lächelt Euch an."]=36,
 ["%s macht sich über Eure Dummheit lustig."]=45,
 ["%s nickt Euch zu."]=159,
 ["%s tanzt mit Euch."]=11,
 ["%s tröstet Euch."]=49,
 ["%s umarmt Euch."]=7,
 ["%s verbeugt sich vor Euch."]=4,
 ["%s winkt Euch zu."]=3,
 ["%s winkt Euch zum Abschied. Lebt wohl!"]=33,
 ["%s zeigt auf Euch."]=47,
 ["%s zuckt mitleidend in Eure Richtung zusammen. Das sah ziemlich schmerzhaft aus!"]=40,
 ["%s zwinkert euch verschmitzt zu."]=37,
 ["%s überschüttet Euch mit Lob."]=48,
} end
if not forever and lang=='esES' then forms={
 ["%s asiente."]=159,
 ["%s baila contigo."]=11,
 ["%s cree que eres un hijo de ogra."]=44,
 ["%s elogia tu buen trabajo."]=13,
 ["%s flirtea contigo."]=41,
 ["%s llora en tu hombro."]=39,
 ["%s se arrodilla ante ti."]=34,
 ["%s se burla de tu insensatez."]=45,
 ["%s se despide de ti con la mano. ¡Adiós!"]=33,
 ["%s se inclina ante ti."]=4,
 ["%s siente admiración por ti."]=48,
 ["%s te abraza."]=7,
 ["%s te aplaude con emoción."]=38,
 ["%s te consuela."]=49,
 ["%s te cuenta un chiste."]=42,
 ["%s te da las gracias."]=160,
 ["%s te da ánimos."]=6,
 ["%s te dice hola cordialmente."]=32,
 ["%s te felicita."]=8,
 ["%s te guiña un ojo con picardía."]=37,
 ["%s te hace una mueca de dolor compasiva. ¡Eso ha tenido que doler!"]=40,
 ["%s te reta a un duelo."]=43,
 ["%s te ruega. Lamentable."]=46,
 ["%s te saluda calurosamente."]=32,
 ["%s te saluda con la mano."]=3,
 ["%s te saluda con respeto."]=5,
 ["%s te señala."]=47,
 ["%s te sonríe."]=36,
 ["%s te tira un beso."]=10,
} end
if not forever and lang=='esMX' then forms={
 ["%s asiente."]=159,
 ["%s baila contigo."]=11,
 ["%s cree que eres un hijo de ogra."]=44,
 ["%s elogia tu buen trabajo."]=13,
 ["%s flirtea contigo."]=41,
 ["%s llora en tu hombro."]=39,
 ["%s se arrodilla ante ti."]=34,
 ["%s se burla de tu insensatez."]=45,
 ["%s se despide de ti con la mano. ¡Hasta luego!"]=33,
 ["%s se inclina ante ti."]=4,
 ["%s siente admiración por ti."]=48,
 ["%s te abraza."]=7,
 ["%s te aplaude con emoción."]=38,
 ["%s te consuela."]=49,
 ["%s te cuenta un chiste."]=42,
 ["%s te da las gracias."]=160,
 ["%s te da ánimos."]=6,
 ["%s te dice hola cordialmente."]=32,
 ["%s te felicita."]=8,
 ["%s te guiña un ojo con picardía."]=37,
 ["%s te hace un gesto de empatía. ¡Eso tiene que haber dolido!"]=40,
 ["%s te reta a un duelo."]=43,
 ["%s te ruega. Qué pena da."]=46,
 ["%s te saluda calurosamente."]=32,
 ["%s te saluda con la mano."]=3,
 ["%s te saluda con respeto."]=5,
 ["%s te señala."]=47,
 ["%s te sonríe."]=36,
 ["%s te tira un beso."]=10,
} end
if not forever and lang=='frFR' then forms={
 ["%s danse avec vous."]=11,
 ["%s fait votre éloge."]=48,
 ["%s flirte avec vous."]=41,
 ["%s pense que votre mère est une Ogresse qui pue. Qui pue la patate."]=44,
 ["%s pleure sur votre épaule."]=39,
 ["%s salue avec respect."]=5,
 ["%s se met à genoux devant vous."]=34,
 ["%s se moque de votre stupidité."]=45,
 ["%s se moque de vous."]=35,
 ["%s s’incline devant vous."]=4,
 ["%s vous acclame."]=6,
 ["%s vous adresse une grimace de compassion. Ça doit faire sacrément mal !"]=40,
 ["%s vous applaudit chaleureusement."]=38,
 ["%s vous congratule."]=8,
 ["%s vous console."]=49,
 ["%s vous dit au revoir. Adieu !"]=33,
 ["%s vous dit une blague."]=42,
 ["%s vous envoie un baiser."]=10,
 ["%s vous fait signe."]=3,
 ["%s vous fait un clin d'œil."]=37,
 ["%s vous fait un signe de tête affirmatif."]=159,
 ["%s vous félicite pour du bon travail."]=13,
 ["%s vous lance un bonjour enthousiaste !"]=32,
 ["%s vous pointe du doigt."]=47,
 ["%s vous propose un duel."]=43,
 ["%s vous remercie."]=160,
 ["%s vous salue chaleureusement."]=32,
 ["%s vous serre dans ses bras. Gros câlin !"]=7,
 ["%s vous sourit."]=36,
 ["%s vous supplie. C’est pitoyable."]=46,
} end
if not forever and lang=='itIT' then forms={
 ["%s ammicca con aria d'intesa verso di te."]=37,
 ["%s annuisce a te."]=159,
 ["%s applaude con foga verso di te."]=38,
 ["%s balla con te."]=11,
 ["%s flirta con te."]=41,
 ["%s indica verso di te."]=47,
 ["%s pensa che tu assomigli a un Ogre."]=44,
 ["%s piange sulla tua spalla."]=39,
 ["%s ride di fronte a te."]=35,
 ["%s si congratula con te."]=8,
 ["%s si inchina di fronte a te."]=4,
 ["%s si inginocchia di fronte a te."]=34,
 ["%s sussulta per te. Deve aver fatto male!"]=40,
 ["%s ti abbraccia."]=7,
 ["%s ti acclama."]=6,
 ["%s ti colma di elogi."]=48,
 ["%s ti conforta."]=49,
 ["%s ti dice addio. Addio!"]=33,
 ["%s ti loda per l'ottimo lavoro."]=13,
 ["%s ti manda un bacio."]=10,
 ["%s ti racconta una barzelletta."]=42,
 ["%s ti ringrazia."]=160,
 ["%s ti saluta calorosamente."]=32,
 ["%s ti saluta con gran rispetto."]=5,
 ["%s ti saluta con la mano."]=3,
 ["%s ti saluta con un sincero benvenuto!"]=32,
 ["%s ti schernisce per la tua stupidità."]=45,
 ["%s ti sfida a duello."]=43,
 ["%s ti sorride."]=36,
 ["%s ti supplica. Toccante."]=46,
} end
if not forever and lang=='koKR' then forms={
 ["%s가 당신과 신나게 춤을 춥니다."]=11,
 ["%s가 당신에게 감사해 합니다."]=160,
 ["%s가 당신에게 결투를 신청합니다."]=43,
 ["%s가 당신에게 경의를 표하며 경례합니다."]=5,
 ["%s가 당신에게 고개를 끄덕입니다."]=159,
 ["%s가 당신에게 따뜻한 인사를 건넵니다."]=32,
 ["%s가 당신에게 무릎을 꿇습니다."]=34,
 ["%s가 당신에게 박수 갈채를 보냅니다."]=38,
 ["%s가 당신에게 손을 흔들며 인사합니다."]=3,
 ["%s가 당신에게 수줍게 고백합니다."]=41,
 ["%s가 당신에게 용기를 북돋아 줍니다!"]=6,
 ["%s가 당신에게 우스갯소리를 합니다."]=42,
 ["%s가 당신에게 윙크합니다."]=37,
 ["%s가 당신에게 자비를 베풀어달라고 간청합니다."]=46,
 ["%s가 당신에게 작별 인사를 합니다. \"다음에 봐요!\""]=33,
 ["%s가 당신에게 정중히 인사합니다."]=4,
 ["%s가 당신에게 찬사를 보냅니다."]=48,
 ["%s가 당신에게 키스를 보냅니다."]=10,
 ["%s가 당신을 껴안습니다."]=7,
 ["%s가 당신을 따뜻하게 맞이합니다."]=32,
 ["%s가 당신을 보며 미소를 짓습니다."]=36,
 ["%s가 당신을 보며 웃습니다."]=35,
 ["%s가 당신을 오우거라고 모욕합니다."]=44,
 ["%s가 당신을 위로합니다."]=49,
 ["%s가 당신을 축하해 줍니다."]=8,
 ["%s가 당신의 고통이 전달된 듯 몸을 움찔합니다. 정말 아프겠네요!"]=40,
 ["%s가 당신의 어깨에 기대어 엉엉 웁니다."]=39,
 ["%s가 당신의 어리석음을 조롱합니다."]=45,
 ["%s가 손을 들어 당신을 가리킵니다."]=47,
 ["%s가 잘 해주었다며 당신을 칭찬합니다."]=13,
 ["%s이 당신과 신나게 춤을 춥니다."]=11,
 ["%s이 당신에게 감사해 합니다."]=160,
 ["%s이 당신에게 결투를 신청합니다."]=43,
 ["%s이 당신에게 경의를 표하며 경례합니다."]=5,
 ["%s이 당신에게 고개를 끄덕입니다."]=159,
 ["%s이 당신에게 따뜻한 인사를 건넵니다."]=32,
 ["%s이 당신에게 무릎을 꿇습니다."]=34,
 ["%s이 당신에게 박수 갈채를 보냅니다."]=38,
 ["%s이 당신에게 손을 흔들며 인사합니다."]=3,
 ["%s이 당신에게 수줍게 고백합니다."]=41,
 ["%s이 당신에게 용기를 북돋아 줍니다!"]=6,
 ["%s이 당신에게 우스갯소리를 합니다."]=42,
 ["%s이 당신에게 윙크합니다."]=37,
 ["%s이 당신에게 자비를 베풀어달라고 간청합니다."]=46,
 ["%s이 당신에게 작별 인사를 합니다. \"다음에 봐요!\""]=33,
 ["%s이 당신에게 정중히 인사합니다."]=4,
 ["%s이 당신에게 찬사를 보냅니다."]=48,
 ["%s이 당신에게 키스를 보냅니다."]=10,
 ["%s이 당신을 껴안습니다."]=7,
 ["%s이 당신을 따뜻하게 맞이합니다."]=32,
 ["%s이 당신을 보며 미소를 짓습니다."]=36,
 ["%s이 당신을 보며 웃습니다."]=35,
 ["%s이 당신을 오우거라고 모욕합니다."]=44,
 ["%s이 당신을 위로합니다."]=49,
 ["%s이 당신을 축하해 줍니다."]=8,
 ["%s이 당신의 고통이 전달된 듯 몸을 움찔합니다. 정말 아프겠네요!"]=40,
 ["%s이 당신의 어깨에 기대어 엉엉 웁니다."]=39,
 ["%s이 당신의 어리석음을 조롱합니다."]=45,
 ["%s이 손을 들어 당신을 가리킵니다."]=47,
 ["%s이 잘 해주었다며 당신을 칭찬합니다."]=13,
} end
if not forever and lang=='ptBR' then forms={
 ["%s abraça você."]=7,
 ["%s acena com a cabeça para você."]=159,
 ["%s acena para você."]=3,
 ["%s acena para você. Adeus!"]=33,
 ["%s acha que você é cria de uma ronquifuça."]=44,
 ["%s aponta para você."]=47,
 ["%s bate palmas com empolgação para você."]=38,
 ["%s chora no seu ombro."]=39,
 ["%s conforta você."]=49,
 ["%s conta uma piada para você."]=42,
 ["%s cumprimenta você calorosamente."]=32,
 ["%s dança com você."]=11,
 ["%s desafia você para um duelo."]=43,
 ["%s dá os parabéns a você."]=8,
 ["%s enaltece você generosamente."]=48,
 ["%s enaltece você pelo trabalho bem feito."]=13,
 ["%s flerta com você."]=41,
 ["%s implora a você. Que patético."]=46,
 ["%s lhe agradece."]=160,
 ["%s pisca para você com segundas intenções."]=37,
 ["%s ri de você."]=35,
 ["%s saúda você com respeito."]=5,
 ["%s saúda você com um oi afetuoso!"]=32,
 ["%s se ajoelha diante de você."]=34,
 ["%s se curva ante você."]=4,
 ["%s se encolhe por empatia a você. Essa deve ter doído!"]=40,
 ["%s sopra um beijo para você."]=10,
 ["%s sorri para você."]=36,
 ["%s vibra com você."]=6,
 ["%s zomba da sua idiotice."]=45,
} end
if not forever and lang=='ruRU' then forms={
 ["%s благодарит вас за хорошую работу."]=13,
 ["%s благодарит вас."]=160,
 ["%s воодушевленно аплодирует вам."]=38,
 ["%s восхваляет вас."]=48,
 ["%s вызывает вас на дуэль."]=43,
 ["%s думает, что вы – отродье пьяного огра."]=44,
 ["%s кивает вам."]=159,
 ["%s кланяется вам."]=4,
 ["%s крепко обнимает вас."]=7,
 ["%s машет вам рукой на прощание. До свидания!"]=33,
 ["%s машет вам рукой."]=3,
 ["%s поздравляет вас."]=8,
 ["%s показывает на вас."]=47,
 ["%s посылает вам воздушный поцелуй."]=10,
 ["%s почтительно отдает вам честь."]=5,
 ["%s преклоняет колени перед вами."]=34,
 ["%s радуется вашим успехам."]=6,
 ["%s рассказывает вам анекдот."]=42,
 ["%s рыдает у вас на плече."]=39,
 ["%s с мольбой смотрит на вас. Выглядит жалко."]=46,
 ["%s сердечно приветствует вас!"]=32,
 ["%s смеется над вами."]=35,
 ["%s смеется над вашей глупостью."]=45,
 ["%s сочувственно морщится при виде вас. Больно, наверное!"]=40,
 ["%s танцует с вами."]=11,
 ["%s тепло вас приветствует."]=32,
 ["%s улыбается вам."]=36,
 ["%s утешает вас."]=49,
 ["%s флиртует с вами."]=41,
 ["%s хитро подмигивает вам."]=37,
} end
if not forever and lang=='zhCN' then forms={
 ["%s为你而欢呼！"]=6,
 ["%s向你挥手告别。再见！"]=33,
 ["%s向你挥手致意。"]=3,
 ["%s向你示好。"]=41,
 ["%s向你表示祝贺。"]=8,
 ["%s向你鞠躬。"]=4,
 ["%s嘲笑你的愚蠢。"]=45,
 ["%s在你面前跪下。"]=34,
 ["%s在和你跳舞。"]=11,
 ["%s在嘲笑你。"]=35,
 ["%s在祈求你。好可怜啊。"]=46,
 ["%s安慰你。"]=49,
 ["%s对于你大加赞赏。"]=48,
 ["%s对你发出了决斗挑战。"]=43,
 ["%s对你点了点头。"]=159,
 ["%s对你表示感谢。"]=160,
 ["%s对你露出了微笑。"]=36,
 ["%s拥抱了你。"]=7,
 ["%s指着你。"]=47,
 ["%s满怀敬意地向你致礼。"]=5,
 ["%s激动地为你鼓掌。"]=38,
 ["%s热情问候你。"]=32,
 ["%s看着你，同情地瑟缩了。那一定很疼！"]=40,
 ["%s真心地向你表示问候。"]=32,
 ["%s神秘地朝你眨了眨眼。"]=37,
 ["%s给了你一个飞吻。"]=10,
 ["%s给你讲了一个笑话。"]=42,
 ["%s认为你是个没有教养的家伙。"]=44,
 ["%s赞扬你的工作完成得很出色。"]=13,
 ["%s靠在你的肩膀上泣不成声。"]=39,
} end
if not forever and lang=='zhTW' then forms={
 ["%s倚靠在你的肩膀上泣不成聲。"]=39,
 ["%s同情地向你皺眉。看起來好痛！"]=40,
 ["%s向你揮手告別。再見！"]=33,
 ["%s向你揮手致意。"]=3,
 ["%s向你發出決鬥要求。"]=43,
 ["%s向你苦苦哀求。真可悲。"]=46,
 ["%s向你表示祝賀。"]=8,
 ["%s向你鞠躬。"]=4,
 ["%s嘲笑你的愚蠢。"]=45,
 ["%s在你面前跪下。"]=34,
 ["%s在和你跳舞。"]=11,
 ["%s在嘲笑你。"]=35,
 ["%s安慰你。"]=49,
 ["%s對你表示感謝。"]=160,
 ["%s對你調情。"]=41,
 ["%s對你露出了微笑。"]=36,
 ["%s對你點了點頭。"]=159,
 ["%s對於你大加讚賞。"]=48,
 ["%s指著你。"]=47,
 ["%s擁抱你。"]=7,
 ["%s滿懷敬意地向你致敬。"]=5,
 ["%s激動地為你鼓掌。"]=38,
 ["%s為你而歡呼。"]=6,
 ["%s熱情問候你。"]=32,
 ["%s真心地向你表示問候。"]=32,
 ["%s神秘地朝你眨了眨眼。"]=37,
 ["%s給了你一個飛吻。"]=10,
 ["%s給你講了一個笑話。"]=42,
 ["%s認為你是個沒有教養的傢伙。"]=44,
 ["%s讚揚你的工作完成得很出色。"]=13,
} end
if not forever and lang=='enUS' then forms={
 ["%s begs you. How pathetic."]=46,
 ["%s blows you a kiss."]=10,
 ["%s bows before you."]=4,
 ["%s challenges you to a duel."]=43,
 ["%s cheers at you."]=6,
 ["%s claps excitedly for you."]=38,
 ["%s comforts you."]=49,
 ["%s commends you on a job well done."]=13,
 ["%s congratulates you."]=8,
 ["%s cries on your shoulder."]=39,
 ["%s dances with you."]=11,
 ["%s flirts with you."]=41,
 ["%s greets you warmly."]=32,
 ["%s greets you with a hearty hello!"]=32,
 ["%s hugs you."]=7,
 ["%s kneels before you."]=34,
 ["%s laughs at you."]=35,
 ["%s lavishes praise upon you."]=48,
 ["%s mocks your foolishness."]=45,
 ["%s nods at you."]=159,
 ["%s points at you."]=47,
 ["%s salutes you with respect."]=5,
 ["%s smiles at you."]=36,
 ["%s tells you a joke."]=42,
 ["%s thanks you."]=160,
 ["%s thinks you are the son of a motherless ogre."]=44,
 ["%s waves at you."]=3,
 ["%s waves goodbye to you. Farewell!"]=33,
 ["%s winces sympathetically at you. That looked like it hurt!"]=40,
 ["%s winks slyly at you."]=37,
} end
local incoming={}
for _,id in pairs(forms) do incoming[id]=true end
local class=select(2,UnitClass('player'))
local book={};local var={};local names={"General","Social","Group & Guild","Combat & PvP","Questing","Progression","Exploration & Travel","Environmental","Economy & Professions","Class Immersion"}
local _,Data=CPAPI.Define,db.Data
local function opt(k,field,name,desc)
 var[k]=_{field;name=name;desc=desc;}
end
local function toggle(k,on,name,desc) opt(k,Data.Bool(on),name,desc) end
local function range(k,v,step,lo,hi,name,desc) opt(k,Data.Range(v,step,lo,hi),name,desc) end
local function header(n) _(names[n+1],'Immersive Emotes') end
local retailOnly={FORTHEALLIANCE=true,FORTHEHORDE=true,HUZZAH=true,IMPRESSED=true,LEAN=true,MAGNIFICENT=true,MOUNTSPECIAL=true,QUACK=true,READ=true,WINCE=true}
local function command(n,token) return not (forever and retailOnly[token]) and _G['EMOTE'..n..'_TOKEN']==token end
local can=C_ChatInfo and C_ChatInfo.PerformEmote and C_Timer and C_Timer.NewTimer
if not can then return end
-- Seed only an unset master for a previously opted-in account or character.
local function migrate()
local scope=db('Settings')
if type(scope)=='table' and db('autoThank')==true and rawget(scope,'immersiveEmotes')==nil and
 (scope==ConsolePortSettings or type(ConsolePortSettings)~='table' or rawget(ConsolePortSettings,'immersiveEmotes')==nil) then
 scope.immersiveEmotes=true
end
end
migrate()
header(0)
toggle('immersiveEmotes',false,'Immersive Emotes','Enable selected automatic reactions. Buff gratitude retains your previous choice. Manual emotes always work.')
toggle('emoteVariation',true,'Contextual Emote Variation','Sometimes use an equivalent native response. Disable to use only the primary emote.')
toggle('emotePersonality',true,'Class Personality Variation','Slightly favor suitable class expressions when variation is enabled.')
range('emoteGlobal',10,1,1,60,'Global cooldown','Seconds between reactions. Match commencement takes precedence.')
range('emoteSocial',60,1,30,180,'Social cooldown','Seconds per player. Buff gratitude also requires five minutes.')
range('emoteEnvironment',300,30,30,1200,'Environmental cooldown','Seconds between environmental responses.')
_('Character Expression','Immersive Emotes')
local profiles={'Balanced','Honorable','Heroic','Friendly','Playful','Stoic','Compassionate','Mischievous','Reserved','Devout'}
-- SavedVariables can replace the load-time table before ADDON_LOADED.
local function character()
 if type(ConsolePortExpression)~='table' then ConsolePortExpression={} end
 return ConsolePortExpression
end
character()
local function known(value)
 for _,v in ipairs(profiles) do if v==value then return v end end
 return 'Balanced'
end
local personality=_{Data.Select('Balanced',unpack(profiles));name='Character Personality';
 desc='Balanced mixes expressions. Honorable favors respect, Heroic celebrates, Friendly welcomes, Playful enjoys humor, Stoic stays composed, Compassionate comforts, Mischievous chuckles, Reserved prefers subtle gestures and Devout favors reverence.'}
local registry=setmetatable({
 RegisterCallback=function(self,...) db:RegisterCallback(...) end,
 UnregisterCallback=function(self,...) db:UnregisterCallback(...) end,
},{__call=function(_,key,...)
 if key=='Settings/emoteCharacter' and select('#',...)>0 then
  character().profile=known(...)
  db:TriggerEvent(key,character().profile)
 end
 return known(character().profile)
end})
CPAPI.EmoteCharacterSetting={registry=registry,field=personality}
toggle('emoteFamiliarity',true,'Social Familiarity','Use verified native relationships to adjust directed reactions. No contact history is saved.')
toggle('emoteMood',true,'Dynamic Character Mood','Recent adventures subtly influence expression. Optional spontaneous expressions use the active mood.')
range('emoteMoodMinutes',5,1,1,20,'Mood duration','Minutes until an experience fades to Neutral.')
_('Spontaneous Expressions','Immersive Emotes')
toggle('emoteSpontaneous',true,'Spontaneous Expressions','Occasional untargeted reactions to mood or verified surroundings.')
toggle('emotePositive',true,'Positive Expressions','Allow cheerful spontaneous expressions, including singing when happy.')
toggle('emoteNegative',true,'Negative Expressions','Allow restrained undirected reactions to setbacks.')
range('emoteMin',3,1,1,10,'Minimum Expression Interval','Minimum minutes between opportunities. Shorter moods can pass in silence.')
range('emoteMax',8,1,1,20,'Maximum Expression Interval','Minutes. Never shorter than the minimum interval.')
toggle('emoteEvolution',true,'Natural Mood Evolution','Let intense experiences settle into calmer moods.')
toggle('emoteIntensity',true,'Mood Intensity Influence','Allow a fading mood to influence the weights and the chance to remain silent.')
local function begin(c,desc)
 header(c)
 toggle('emoteGroup'..c,c==1,names[c+1],desc)
end
local function capable(id,family)
 if family=='match' or family=='preparation' or family=='result' then return C_PvP and C_PvP.GetActiveMatchState and Enum.PvPMatchState and (family~='result' or GetBattlefieldArenaFaction) end
 if family=='trainer' then return C_Trainer and C_Trainer.GetTrainerType and Enum.TrainerType end
 if family=='standing' then return C_Reputation and C_Reputation.GetFactionDataByID end
 if family=='profession' then return GetProfessions and GetProfessionInfo end
 if family=='mount' then return C_MountJournal and C_MountJournal.GetMountInfoByID and (id~=89 or C_MountJournal.GetMountIDs) end
 if family=='quest' then return C_QuestLog and (id==20 or (C_QuestLog.GetQuestTagInfo and Enum.QuestTag)) end
 if family=='revival' then return hooksecurefunc and (id==136 and RetrieveCorpse or id==2 and AcceptResurrect) end
 if family=='sale' then return GetInboxInvoiceInfo and GetInboxNumItems end
 if family=='duel' then return DUEL_WINNER_KNOCKOUT or DUEL_WINNER_RETREAT end
 if id==100 then return C_PetJournal and C_PetJournal.GetPetInfoByPetID end
 if id==101 then return PlayerHasToy end
 if id==122 then return C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo end
 if id==189 then return UnitHonorLevel end
 return true
end
local function add(id,client,who,c,priority,family,directed,reply,cmd,n,title,desc,t1,n1,t2,n2)
 if not capable(id,family) or who and who~=class or client=='F' and not forever or client=='R' and forever or reply and not incoming[id] or not command(n,cmd) then return end
 if id==1 and not (C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID) then return end
 local k=id==1 and 'autoThank' or 'emoteAction'..id
 book[id]={key=k,group=c,p=priority,family=family,unit=directed,cmd=cmd,a=t1 and command(n1,t1) and t1,b=t2 and command(n2,t2) and t2,excluded=(t1 and not command(n1,t1)) or (t2 and not command(n2,t2))}
 toggle(k,c~=1 and id~=130,title,'/'..cmd:lower()..'  '..desc)
end
begin(1,"Only confirmed directed formats and identifiable players. Buffs require solo play. Social actions can be switched individually.")
add(1,nil,nil,1,2,"buff",true,false,"THANK",98,"Automatic Thank You Emote","Only verified solo buffs. Once per player every five minutes.","BOW",17)
add(2,nil,nil,1,2,"revival",true,false,"THANK",98,"Another player successfully resurrects the character","No anonymous, cross-zone or ambiguous revives. Acceptance attribution cannot be independently proven.","BOW",17)
add(3,nil,nil,1,2,"response",true,true,"WAVE",102,"Receiving a directed wave","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","HELLO",56,"SMILE",145)
add(4,nil,nil,1,2,"response",true,true,"BOW",17,"Receiving a directed bow","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","SALUTE",79)
add(5,nil,nil,1,2,"response",true,true,"SALUTE",79,"Receiving a directed salute","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","BOW",17)
add(6,nil,nil,1,2,"response",true,true,"CHEER",21,"Receiving a directed cheer","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","CLAP",24,"APPLAUD",5)
add(7,nil,nil,1,2,"response",true,true,"HUG",57,"Receiving a directed hug","Only unambiguous supported localized forms and resolvable senders. No inference from chat.")
add(8,nil,nil,1,2,"response",true,true,"THANK",98,"Being congratulated","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","BLUSH",12,"SMILE",145)
add(9,nil,nil,1,2,"trade",true,false,"THANK",98,"Successfully completing a trade","Food by consumable subclass. Gifts require one-way exchange. No anonymous or unresolved trades.","NOD",68,"BOW",17)
add(10,nil,nil,1,2,"response",true,true,"KISS",59,"Receiving a directed kiss","KISS is the native directed blown kiss.")
add(11,nil,nil,1,2,"response",true,true,"DANCE",35,"Another player dances with the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.")
add(13,nil,nil,1,2,"response",true,true,"THANK",98,"Receiving a compliment","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","BLUSH",12,"SMILE",145)
add(28,nil,nil,1,2,"trade",true,false,"THANK",98,"Receiving food or drinks from another player","Food by consumable subclass. Gifts require one-way exchange. No anonymous or unresolved trades.","BOW",17)
add(32,nil,nil,1,2,"response",true,true,"HELLO",56,"Receiving a directed greeting","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","WAVE",102,"GREET",49)
add(33,nil,nil,1,2,"response",true,true,"BYE",19,"Receiving a directed farewell","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","WAVE",102)
add(34,nil,nil,1,2,"response",true,true,"BOW",17,"Another player kneels before the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","SALUTE",79)
add(35,nil,nil,1,2,"response",true,true,"LAUGH",61,"Another player laughs with the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","CHUCKLE",23,"GIGGLE",46)
add(36,nil,nil,1,2,"response",true,true,"SMILE",145,"Receiving a directed smile","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","GRIN",50)
add(37,nil,nil,1,2,"response",true,true,"WINK",168,"Receiving a directed wink","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","SMILE",145)
add(38,nil,nil,1,2,"response",true,true,"BOW",17,"Another player claps for the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","THANK",98)
add(39,nil,nil,1,2,"response",true,true,"COMFORT",111,"Another player cries toward the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","SOOTHE",135)
add(40,"R",nil,1,2,"response",true,true,"THANK",98,"Receiving sympathy","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","BOW",17)
add(41,nil,nil,1,2,"response",true,true,"FLIRT",165,"Receiving a directed flirt","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","SMILE",145)
add(42,nil,nil,1,2,"response",true,true,"LAUGH",61,"Another player tells a joke to the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","CHUCKLE",23,"GIGGLE",46)
add(43,nil,nil,1,2,"response",true,true,"READY",127,"Receiving a directed challenge emote","Only unambiguous supported localized forms and resolvable senders. No inference from chat.")
add(44,nil,nil,1,2,"response",true,true,"SHRUG",84,"Receiving an insult","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","SIGH",86)
add(45,nil,nil,1,2,"response",true,true,"SIGH",86,"Being mocked","Only unambiguous supported localized forms and resolvable senders. No inference from chat.")
add(46,nil,nil,1,2,"response",true,true,"NO",67,"Another player begs the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.")
add(47,nil,nil,1,2,"response",true,true,"WAVE",102,"Another player points at the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","NOD",68)
add(48,nil,nil,1,2,"response",true,true,"THANK",98,"Receiving praise","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","BLUSH",12,"SMILE",145)
add(49,nil,nil,1,2,"response",true,true,"THANK",98,"Being comforted","Only unambiguous supported localized forms and resolvable senders. No inference from chat.","BOW",17)
add(159,nil,nil,1,2,"response",true,true,"NOD",68,"Receiving a directed nod","Only unambiguous supported localized forms and resolvable senders. No inference from chat.")
add(160,nil,nil,1,2,"response",true,true,"WELCOME",103,"Another player thanks the character","Only unambiguous supported localized forms and resolvable senders. No inference from chat.")
begin(2,"No automatic summons or unverified assists.")
add(50,nil,nil,2,5,"group",false,false,"HELLO",56,"Joining a party","GROUP_JOINED or GROUP_LEFT with previous and current group kind","WAVE",102,"GREET",49)
add(51,nil,nil,2,5,"group",false,false,"SALUTE",79,"Joining a raid","GROUP_JOINED or GROUP_LEFT with previous and current group kind","BOW",17)
add(52,nil,nil,2,5,"group",false,false,"BYE",19,"Leaving a party","GROUP_JOINED or GROUP_LEFT with previous and current group kind","WAVE",102)
add(53,nil,nil,2,5,"group",false,false,"BYE",19,"Leaving a raid","GROUP_JOINED or GROUP_LEFT with previous and current group kind","WAVE",102)
add(54,nil,nil,2,5,"guild",false,false,"CHEER",21,"Joining a guild","No historical roster or unconfirmed applications","CLAP",24)
add(56,nil,nil,2,2,"ready",false,false,"READY",127,"Confirming a ready check","READY_CHECK and READY_CHECK_CONFIRM with player or complete roster readiness")
add(57,nil,nil,2,2,"ready",false,false,"CHARGE",159,"Entire group becomes ready","READY_CHECK and READY_CHECK_CONFIRM with player or complete roster readiness")
add(164,nil,nil,2,3,"victory",false,false,"THANK",98,"Completing a dungeon with a group","Native completions only. No finality inferred from a boss kill.","BOW",17)
add(165,nil,nil,2,3,"victory",false,false,"SALUTE",79,"Completing a raid with a group","Native completions only. No finality inferred from a boss kill.","BOW",17)
begin(3,"Match starts require a preparation transition. No generic elite kills or speculative duel starts.")
add(190,nil,nil,3,4,"mana",false,false,"OOM",162,"Entering Low Mana","Once when the active mana bar crosses the readable warning threshold. Uses the shared cooldown.")
range('emoteCritical',10,1,1,25,'Critical health','Percentage of health or less during combat.')
add(15,nil,nil,3,3,"victory",false,false,"CHEER",21,"Completing a dungeon","Native completions only. No finality inferred from a boss kill.","VICTORY",101,"HUZZAH",624)
add(16,nil,nil,3,3,"victory",false,false,"CHEER",21,"Completing a raid","Native completions only. No finality inferred from a boss kill.","VICTORY",101,"HUZZAH",624)
add(18,nil,nil,3,4,"duel",false,false,"BOW",17,"Winning a duel","Only native result formats explicitly naming this character")
add(19,nil,nil,3,4,"duel",false,false,"CRY",32,"Losing a duel","Only native result formats explicitly naming this character")
add(24,nil,nil,3,4,"result",false,false,"CHEER",21,"Winning a battleground","PVP_MATCH_COMPLETE winner vs native arena faction in observed match","VICTORY",101,"HUZZAH",624)
add(30,nil,nil,3,1,"match",false,false,"CHARGE",159,"Actual battleground commencement","PVP_MATCH_STATE_CHANGED + PVP_MATCH_ACTIVE / Waiting or StartUp to Engaged, with instance kind")
add(31,nil,nil,3,1,"match",false,false,"CHARGE",159,"Actual arena commencement","PVP_MATCH_STATE_CHANGED + PVP_MATCH_ACTIVE / Waiting or StartUp to Engaged, with instance kind")
add(62,nil,nil,3,4,"victory",false,false,"ROAR",76,"Defeating a world boss","Requires boss token and worldboss classification","VICTORY",101,"HUZZAH",624)
add(63,nil,nil,3,4,"victory",false,false,"CHEER",21,"Defeating a dungeon boss","ENCOUNTER_START and successful matching ENCOUNTER_END in party or raid","VICTORY",101,"HUZZAH",624)
add(64,nil,nil,3,4,"victory",false,false,"ROAR",76,"Defeating a raid boss","ENCOUNTER_START and successful matching ENCOUNTER_END in party or raid","VICTORY",101,"HUZZAH",624)
add(66,nil,nil,3,4,"recovery",false,false,"SIGH",86,"Surviving combat with critically low health","Readable health only. Combat end without low-health evidence is ignored.")
add(69,nil,nil,3,2,"challenge",false,false,"READY",127,"Receiving a duel challenge","DUEL_REQUESTED from another player")
add(71,nil,nil,3,4,"result",false,false,"CRY",32,"Losing a battleground","PVP_MATCH_COMPLETE winner vs native arena faction in observed match")
add(72,nil,nil,3,4,"result",false,false,"CHEER",21,"Winning an arena","PVP_MATCH_COMPLETE winner vs native arena faction in observed match","VICTORY",101,"HUZZAH",624)
add(73,nil,nil,3,4,"result",false,false,"CRY",32,"Losing an arena","PVP_MATCH_COMPLETE winner vs native arena faction in observed match")
add(75,nil,nil,3,2,"preparation",false,false,"READY",127,"Battleground preparation begins","PVP_MATCH_STATE_CHANGED + PVP_MATCH_ACTIVE / Waiting or StartUp to Engaged, with instance kind")
add(136,nil,nil,3,4,"revival",false,false,"SIGH",86,"Successfully recovering the character's corpse","No ambiguous releases")
begin(4,"Only verified turn-ins, classifications and timer evidence.")
add(20,"F",nil,4,3,"quest",false,false,"CHEER",21,"Completing an attunement","Only Drakefire Amulet route. Group keys are not permanent access.","HUZZAH",624,"HAPPY",55)
add(97,nil,nil,4,5,"quest",false,false,"CHEER",21,"Completing a dungeon quest","Requires cached classification before removal or expiry","HUZZAH",624,"HAPPY",55)
add(98,nil,nil,4,5,"quest",false,false,"CHEER",21,"Completing a raid quest","Requires cached classification before removal or expiry","HUZZAH",624,"HAPPY",55)
add(148,nil,nil,4,5,"quest",false,false,"CHEER",21,"Completing a timed quest","Requires cached classification before removal or expiry","HUZZAH",624,"HAPPY",55)
add(149,nil,nil,4,5,"quest",false,false,"SIGH",86,"Failing a timed quest","Requires cached classification before removal or expiry")
add(151,"R",nil,4,3,"achievement",false,false,"CHEER",21,"Completing a seasonal event milestone","Category-specific reactions require verified native categories","HUZZAH",624,"HAPPY",55)
begin(5,"Only new accomplishments. No awards for loading history.")
range('emoteQuality',4,1,4,5,'Minimum loot quality','4 for epic and legendary, 5 for legendary only.')
add(14,nil,nil,5,5,"level",false,false,"CHEER",21,"Leveling up","PLAYER_LEVEL_UP and effective level cap","HUZZAH",624,"HAPPY",55)
add(22,nil,nil,5,3,"level",false,false,"CHEER",21,"Reaching maximum character level","PLAYER_LEVEL_UP and effective level cap","HUZZAH",624,"HAPPY",55)
add(23,nil,nil,5,3,"standing",false,false,"CHEER",21,"Reaching Exalted reputation","Previously observed faction, excluding paragon and friendship bars","HUZZAH",624,"HAPPY",55)
add(88,nil,nil,5,5,"learn",false,false,"CHEER",21,"Learning a new riding skill","Curated riding, teleport, portal and summon spells only","HUZZAH",624,"HAPPY",55)
add(89,"R",nil,5,3,"mount",false,false,"CHEER",21,"Obtaining the first mount","Requires initialized journal. No mount summons.","HUZZAH",624,"HAPPY",55)
add(90,nil,nil,5,3,"loot",false,false,"GASP",44,"Obtaining a legendary item","Only attributable self loot with readable item data","AMAZE",2,"AWE",383)
add(91,nil,nil,5,5,"loot",false,false,"CHEER",21,"Obtaining an epic item","Only attributable self loot with readable item data","HUZZAH",624,"HAPPY",55)
add(92,"R",nil,5,5,"title",false,false,"CHEER",21,"Obtaining a new title","Only available localized template","HUZZAH",624,"HAPPY",55)
add(93,"R",nil,5,3,"achievement",false,false,"CHEER",21,"Completing an achievement","Category-specific reactions require verified native categories","HUZZAH",624,"HAPPY",55)
add(94,nil,nil,5,5,"standing",false,false,"CHEER",21,"Reaching Honored reputation","Previously observed faction, excluding paragon and friendship bars","HUZZAH",624,"HAPPY",55)
add(95,nil,nil,5,5,"standing",false,false,"CHEER",21,"Reaching Revered reputation","Previously observed faction, excluding paragon and friendship bars","HUZZAH",624,"HAPPY",55)
add(99,"R",nil,5,5,"mount",false,false,"CHEER",21,"Unlocking a new mount","Requires initialized journal. No mount summons.","HUZZAH",624,"HAPPY",55)
add(100,"R",nil,5,5,"collection",false,false,"CHEER",21,"Unlocking a new battle pet","NEW_PET_ADDED and live pet journal readback","HUZZAH",624,"HAPPY",55)
add(101,"R",nil,5,5,"collection",false,false,"CHEER",21,"Unlocking a new toy","NEW_TOY_ADDED and PlayerHasToy","HUZZAH",624,"HAPPY",55)
add(189,"R",nil,5,3,"honor",false,false,"CHEER",21,"Gaining an Honor level","HONOR_LEVEL_UPDATE and increase over previous player Honor level","HUZZAH",624,"HAPPY",55)
begin(6,"Only recognizable discoveries and verified capital maps.")
add(76,nil,nil,6,6,"explore",false,false,"GASP",44,"Discovering a new geographical zone","Requires exact localized zone or subzone announcement","AMAZE",2,"AWE",383)
add(77,nil,nil,6,6,"explore",false,false,"LOOK",449,"Discovering a new area within a zone","Requires exact localized zone or subzone announcement","CURIOUS",33)
add(78,nil,nil,6,6,"travel",false,false,"CHEER",21,"Discovering a new flight path","Native ERR_NEWTAXIPATH announcement","HUZZAH",624,"HAPPY",55)
add(79,"R",nil,6,3,"achievement",false,false,"CHEER",21,"Fully exploring a zone","Category-specific reactions require verified native categories","HUZZAH",624,"HAPPY",55)
add(80,nil,nil,6,6,"travel",false,false,"SHIVER",129,"Entering an opposing faction capital","Only unambiguous Stormwind, Ironforge, Orgrimmar and Thunder Bluff map IDs","SHUDDER",430)
add(155,nil,nil,6,7,"rest",false,false,"LOOK",449,"Remaining idle near a verified waterfall location","Only reviewed subzones. No nearby scans or inferred weather.")
add(156,nil,nil,6,7,"rest",false,false,"LOOK",449,"Remaining idle at a verified mountain summit","Only reviewed subzones. No nearby scans or inferred weather.")
begin(7,"Requires idle, safe conditions. Unknown weather and animation states are excluded.")
range('emoteIdle',60,5,20,600,'Inactivity threshold','Seconds after observed activity stops.')
range('emoteTavern',30,5,15,600,'Tavern threshold','Seconds in a verified inn.')
add(25,nil,nil,7,7,"rest",false,false,"SIT",87,"Prolonged inactivity","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(26,nil,nil,7,7,"leader",false,false,"SALUTE",79,"Interacting with a friendly faction leader","Only positively identified faction and class leaders","NOD",68)
add(27,nil,nil,7,7,"rest",false,false,"SIT",87,"Remaining idle inside a tavern","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(29,nil,nil,7,7,"rest",false,false,"SLEEP",88,"Going AFK","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(102,nil,nil,7,7,"rest",false,false,"SHIVER",129,"Remaining idle in a snowy environment","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.","SHUDDER",430)
add(104,nil,nil,7,7,"rest",false,false,"SWEAT",451,"Remaining idle in a hot desert","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(106,nil,nil,7,7,"rest",false,false,"LOOK",449,"Remaining idle near a verified scenic viewpoint","Only reviewed subzones. No nearby scans or inferred weather.")
add(107,nil,nil,7,7,"rest",false,false,"GROAN",51,"Remaining idle while injured","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(109,nil,nil,7,7,"rest",false,false,"YAWN",107,"Returning from prolonged inactivity","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(114,"F",nil,7,7,"trainer",false,false,"BOW",17,"Interacting with a class trainer","Class trainer only on original class training client","NOD",68)
add(115,nil,nil,7,7,"trainer",false,false,"BOW",17,"Interacting with a profession trainer","Class trainer only on original class training client","NOD",68)
add(116,nil,nil,7,7,"leader",false,false,"KNEEL",60,"Interacting with a friendly racial leader","Only positively identified faction and class leaders","BOW",17)
add(167,"R",nil,7,7,"rest",false,false,"READ",453,"Remaining idle inside a library","Only reviewed subzones. No nearby scans or inferred weather.")
add(168,nil,nil,7,7,"rest",false,false,"PRAY",75,"Remaining idle inside a temple","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(169,nil,nil,7,7,"rest",false,false,"MOURN",66,"Remaining idle inside a graveyard","Only reviewed subzones. No nearby scans or inferred weather.")
add(170,"R",nil,7,7,"rest",false,false,"KNEEL",60,"Remaining idle near a memorial","Only reviewed subzones. No nearby scans or inferred weather.")
add(171,nil,nil,7,7,"rest",false,false,"COWER",29,"Remaining idle in a verified dangerous environment","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
begin(8,"No celebrations for listings, unverified gifts or unknown sales.")
range('emoteSale',100,10,10,50000,'Expensive sale','Minimum gold on a new seller invoice.')
range('emoteSkill',75,5,10,300,'Skill milestone','Celebrate each multiple of this skill level.')
add(21,nil,nil,8,3,"profession",false,false,"CHEER",21,"Reaching maximum profession skill","Only readable primary profession transitions. No initial awards.","HUZZAH",624,"HAPPY",55)
add(86,nil,nil,8,5,"profession",false,false,"CHEER",21,"Learning a new profession","Only readable primary profession transitions. No initial awards.","HUZZAH",624,"HAPPY",55)
add(87,nil,nil,8,5,"profession",false,false,"CHEER",21,"Reaching a major profession skill milestone","Only readable primary profession transitions. No initial awards.","HUZZAH",624,"HAPPY",55)
add(119,nil,nil,8,5,"sale",false,false,"CHEER",21,"Confirmed sale of an expensive item","New readable sale invoice while mailbox is open. No existing mail or listing.","HUZZAH",624,"HAPPY",55)
add(120,"R",nil,8,5,"craft",false,false,"CHEER",21,"Successfully crafting an epic item","No recraft or unconfirmed items","HUZZAH",624,"HAPPY",55)
add(121,"R",nil,8,3,"craft",false,false,"GASP",44,"Successfully crafting a legendary item","No recraft or unconfirmed items","AMAZE",2,"AWE",383)
add(122,"R",nil,8,5,"recipe",false,false,"CHEER",21,"Discovering a new profession recipe","NEW_RECIPE_LEARNED and live learned flag","HUZZAH",624,"HAPPY",55)
add(124,nil,nil,8,2,"trade",true,false,"THANK",98,"Receiving a verified player gift","Food by consumable subclass. Gifts require one-way exchange. No anonymous or unresolved trades.","BOW",17)
begin(9,"Only available reactions for your current class.")
add(130,"F","PALADIN",9,2,"buff",true,false,"THANK",98,"Receiving a blessing from another Paladin","Forever blessings use the direct class spell allowlist. No unattributed aura.","BOW",17)
add(131,"R","PALADIN",9,7,"rest",false,false,"PRAY",75,"Remaining idle inside a cathedral","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(132,nil,"PALADIN",9,4,"victory",false,false,"ROAR",76,"Defeating an undead boss","Requires one readable encounter boss and matching native creature type.","VICTORY",101,"HUZZAH",624)
add(133,nil,"PALADIN",9,4,"victory",false,false,"ROAR",76,"Defeating a demon boss","Requires one readable encounter boss and matching native creature type.","VICTORY",101,"HUZZAH",624)
add(134,"F","PALADIN",9,5,"leader",false,false,"KNEEL",60,"Interacting with a Paladin class leader","Only positively identified faction and class leaders","BOW",17)
add(176,nil,"PALADIN",9,7,"rest",false,false,"PRAY",75,"Remaining idle at a sacred location","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(178,nil,"WARRIOR",9,4,"duel",false,false,"ROAR",76,"Winning a duel","Only native result formats explicitly naming this character","VICTORY",101,"HUZZAH",624)
add(179,nil,"ROGUE",9,4,"recovery",false,false,"SNICKER",141,"Successfully escaping combat through Vanish","No other escape assumed","CHUCKLE",23)
add(180,nil,"HUNTER",9,5,"tame",false,false,"CHEER",21,"Taming a new pet","Both signals required within the same short window","HUZZAH",624,"HAPPY",55)
add(182,nil,"SHAMAN",9,7,"rest",false,false,"KNEEL",60,"Remaining idle at an elemental shrine","Observed activity only, no complete native animation or idle feed. Require fresh movement and known state.")
add(183,nil,"MAGE",9,5,"learn",false,false,"CHEER",21,"Learning a new teleport or portal","Curated riding, teleport, portal and summon spells only","HUZZAH",624,"HAPPY",55)
add(184,nil,"WARLOCK",9,5,"learn",false,false,"LAUGH",61,"Unlocking a new demon companion","Curated riding, teleport, portal and summon spells only")
add(187,"R","DEMONHUNTER",9,4,"victory",false,false,"ROAR",76,"Defeating a significant demon encounter","Requires one readable encounter boss and matching native creature type.","VICTORY",101,"HUZZAH",624)
local idle={}
local function pool(id,kind,positive,name,num,a,an,b,bn)
 if not command(num,name) then return end
 idle[kind]={id=id,feeling=kind,positive=positive,p=8,family='spontaneous',cmd=name,
  a=a and command(an,a) and a,b=b and command(bn,b) and b,excluded=(a and not command(an,a)) or (b and not command(bn,b))}
end
pool(901,"Happy",true,"SING",433,"WHISTLE",105,"SMILE",145)
pool(902,"Victorious",true,"CHEER",21,"ROAR",76,"SING",433)
pool(903,"Excited",true,"CHEER",21,"SING",433,"HAPPY",55)
pool(904,"Relaxed",true,"WHISTLE",105,"SMILE",145)
pool(905,"Adventurous",true,"LOOK",449,"WHISTLE",105,"SING",433)
pool(906,"Amused",true,"CHUCKLE",23,"GIGGLE",46,"LAUGH",61)
pool(907,"Relieved",true,"SIGH",86,"SMILE",145)
pool(908,"Proud",true,"FLEX",42,"SALUTE",79,"CHEER",21)
pool(909,"Sad",false,"CRY",32,"SIGH",86)
pool(910,"Disappointed",false,"SIGH",86,"FROWN",43,"SHRUG",84)
pool(911,"Frustrated",false,"GROAN",51,"SIGH",86)
pool(912,"Angry",false,"GROWL",147,"GROAN",51)
pool(913,"Exhausted",false,"YAWN",107,"GROAN",51)
pool(914,"Nervous",false,"SHIVER",129,"FIDGET",41)
pool(915,"Solemn",false,"SIGH",86,"MOURN",66)
pool(916,"Bored",false,"YAWN",107,"BORED",14)
pool(917,"Confused",false,"CONFUSED",25,"SHRUG",84,"SCRATCH",80)
_('Environmental Expressions','Immersive Emotes')
toggle('emoteEnv',true,'Spontaneous Environmental Expressions','Use verified surroundings at the existing spontaneous interval. Requires Spontaneous Expressions.')
toggle('emoteNature',true,'Natural Environment Expressions','Only reviewed places. Landscape and live weather are separate.')
toggle('emoteSettlement',true,'Settlement and Building Expressions','Recognized capitals and specific places only.')
if GetGameTime then toggle('emoteTime',true,'Time-Based Expressions','Early morning and late night by realm clock. No inferred sunrise or sunset.') end
local weather=C_Weather and C_Weather.GetCurrentWeather and Enum and Enum.WeatherType
if weather then toggle('emoteWeather',true,'Weather-Based Expressions','Native rain, snow or sandstorm outdoors. Fog and thunder cannot be distinguished.') end
toggle('emoteActivity',true,'Activity-Based Expressions','Safe lulls only. No campfire, boarding, fishing or nearby-water detection.')
toggle('emoteNeutral',true,'Environmental Expressions During Neutral Mood','Allow a reaction even when no mood is active.')
toggle('emoteTravel',true,'Safe Travel Expressions','Only reviewed non-posture reactions while walking, running or riding on the ground. No flying or vehicle reactions.')
local surroundings={}
local function site(n,title,related,cmd,num,a,an,b,bn)
 if not command(num,cmd) then return end
 local k=related and 'emoteAction'..related or 'emoteSite'..n
 if not related then toggle(k,true,title,'Occasional reaction in this context. Primary /'..cmd:lower()..'.') end
 surroundings[n]={id=1000+n,site=n,key=k,related=related,p=8,family='rest',cmd=cmd,a=a and command(an,a) and a,b=b and command(bn,b) and b}
end
-- Environmental and contextual variants share existing behavior switches.
site(1,"Forest",nil,"SING",433,"WHISTLE",105,"LOOK",449)
site(2,"Snowy region",102,"SHIVER",129,"COLD",110)
site(3,"Desert",104,"SWEAT",451,"THIRSTY",139,"SIGH",86)
site(4,"Jungle",nil,"LOOK",449,"GASP",44,"SCRATCH",80)
site(5,"Swamp",nil,"COUGH",28,"SHIVER",129)
site(6,"Mountains",nil,"LOOK",449,"GASP",44)
site(7,"Beach or coastline",nil,"WHISTLE",105,"SING",433)
site(8,"Open grasslands",nil,"WHISTLE",105,"SING",433)
site(9,"Dark forest",nil,"SHIVER",129,"PEER",71)
site(10,"Volcanic region",nil,"SWEAT",451,"COUGH",28,"GASP",44)
site(11,"Underground cave",nil,"PEER",71,"LISTEN",118,"LOOK",449)
site(12,"Corrupted or plagued region",nil,"COUGH",28,"SHUDDER",430)
site(13,"Capital city",nil,"WHISTLE",105,"LOOK",449,"SMILE",145)
site(14,"Tavern",27,"SING",433,"DRINK",36)
site(15,"Cathedral or temple",168,"PRAY",75,"KNEEL",60)
if not forever then site(16,"Library",167,"READ",453,"PONDER",121,"THINK",441) end
site(17,"Graveyard",169,"MOURN",66,"SIGH",86,"PRAY",75)
site(18,"Military outpost",nil,"SALUTE",79,"READY",127)
if not forever then site(19,"Blacksmith or forge",nil,"SWEAT",451) end
site(20,"Farm",nil,"WHISTLE",105)
if not forever then site(21,"Abandoned settlement",nil,"PEER",71,"SHIVER",129,"LISTEN",118) end
site(22,"Ruins",nil,"PONDER",121,"LOOK",449,"GASP",44)
if GetGameTime then site(23,"Early morning",nil,"YAWN",107) end
if GetGameTime then site(26,"Late night",nil,"YAWN",107) end
if weather and weather.Rain~=nil then site(27,"Rain",nil,"SIGH",86,"SHIVER",129) end
if weather and weather.Snow~=nil then site(28,"Snowfall",nil,"SHIVER",129,"COLD",110) end
site(32,"Travelling peacefully",nil,"SING",433,"WHISTLE",105)
site(35,"Waiting inside a dungeon",nil,"PEER",71,"READY",127)
site(36,"Waiting inside a raid",nil,"SALUTE",79,"READY",127)
site(37,"Resting after combat",nil,"SIGH",86)
site(38,"Standing near a scenic location",106,"LOOK",449,"PONDER",121,"GASP",44)
site(40,"Remaining in hostile territory",171,"PEER",71,"LISTEN",118,"SHIVER",129)
if weather and weather.Sandstorm~=nil then site(41,"Sandstorm",nil,"COUGH",28,"LOOK",449) end
if not next(book) then return end
if not next(incoming) and var.emoteGroup1 then var.emoteGroup1.desc='No verified directed formats for this locale. Direct player assistance remains available.' end
local transport={BREATH=true,SEARCH=true,EYEBROW=true,BADFEELING=true,SUSPICIOUS=true,WHISTLE=true,SMILE=true,LOOK=true,SHIVER=true,COLD=true,SWEAT=true,THIRSTY=true,SIGH=true,SHUDDER=true,PEER=true,LISTEN=true,FROWN=true,GROAN=true,YAWN=true,SCRATCH=true,HAPPY=true,COUGH=true,AMAZE=true,AWE=true,THINK=true,GAZE=true,TWIDDLE=true,FIDGET=true,BLINK=true,TIRED=true,SURPRISED=true,NERVOUS=true,GRIN=true,SAD=true,PROUD=true}
local extras={}
local function context(n,cmd,num)
 if command(num,cmd) then extras[n]={id=n,p=8,family='rest',cmd=cmd} end
end
if GetGameTime then context(1042,'LOOK',449);context(1043,'GAZE',45) end
context(1044,'LOOK',449)
context(1045,'SIGH',86)
-- Untargeted quiet time uses the existing ambient draw and rest gates.
-- It is neither an invented mood nor a second geographical location.
context(1046,'THINK',441)
for _,x in pairs(idle) do extras[x.id]=x end
for _,x in pairs(surroundings) do extras[x.id]=x end
local ids={HICCUP=396,BURP=18,CONFUSED=25,SCRATCH=80,CRY=32,TAP=97,DING=389,AGREE=1,CURTSEY=34,SHY=85,BASHFUL=6,COMMEND=154,PRAISE=123,ENCOURAGE=375,HIGHFIVE=380,WHOA=517,BOGGLE=108,ROFL=77,EYEBROW=377,SEARCH=427,SCARED=150,INTRODUCE=115,BREATH=371,DOUBT=373,SUSPICIOUS=440,BADFEELING=385,AMAZE=2,APPLAUD=5,AWE=383,BLINK=11,BLUSH=12,BOUNCE=15,BOW=17,CHEER=21,CHUCKLE=23,CLAP=24,COLD=110,COMFORT=111,COUGH=28,CURIOUS=33,DANCE=35,DRINK=36,FIDGET=41,FLEX=42,FROWN=43,GASP=44,GAZE=45,GIGGLE=46,GREET=49,GRIN=50,GROAN=51,GROWL=147,GUFFAW=53,HAIL=54,HAPPY=55,HELLO=56,HUZZAH=624,KNEEL=60,LAUGH=61,LISTEN=118,LOOK=449,MOURN=66,MUTTER=407,NERVOUS=408,NOD=68,PAT=169,PEER=71,PONDER=121,PRAY=75,PROUD=413,PUZZLE=125,ROAR=76,SAD=423,SALUTE=79,SHIVER=129,SHRUG=84,SHUDDER=430,SIGH=86,SING=433,SIT=87,SMILE=145,SNICKER=141,SOOTHE=135,SURPRISED=92,SWEAT=451,THANK=98,THINK=441,THIRSTY=139,TIRED=100,TWIDDLE=443,VICTORY=101,WAVE=102,WHISTLE=105,WINK=168,YAWN=107,YW=452}
local function include(x,token)
 if not token or token~=x.cmd and token~=x.a and token~=x.b and not command(ids[token],token) then return end
 if not x.tokens then x.tokens={} end
 if x.tokens[token] then return end
 x.tokens[token]=true
 x.tokens[#x.tokens+1]=token
end
for _,group in ipairs({book,extras}) do
 for _,x in pairs(group) do include(x,x.cmd);include(x,x.a);include(x,x.b) end
end
-- Author recommendations by intent, never by visual animation ID or translated alias.
local function enrich(ids,words)
 for id in ids:gmatch('%d+') do
  local index=tonumber(id)
  local x=book[index] or extras[index]
  if x then
   for token in words:gmatch('%S+') do include(x,token) end
  end
 end
end
enrich('1 2 9 28 40 49 124 130 164','NOD SALUTE SMILE BOW THANK')
enrich('3 32 47 50','GREET HELLO WAVE SMILE HAIL')
enrich('4 5 26 34 114 115','NOD BOW SALUTE')
enrich('6 54','CLAP APPLAUD CHEER HAPPY')
enrich('7','SMILE BLUSH')
enrich('8 13 38 48','BOW THANK BLUSH SMILE NOD')
enrich('10 37 41','BLUSH SMILE WINK')
enrich('11','CLAP CHEER')
enrich('14 20 21 22 23 78 79 86 87 88 89 91 92 93 94 95 97 98 99 100 101 119 120 122 148 151 183 189','HAPPY PROUD GRIN APPLAUD VICTORY SMILE FLEX HUZZAH')
enrich('15 16 24 62 63 64 72 132 133 178 187','ROAR CHEER VICTORY HUZZAH FLEX PROUD APPLAUD')
enrich('18','SALUTE NOD')
enrich('25','YAWN TIRED')
enrich('27','DRINK YAWN SIGH')
enrich('33 52 53','WAVE SALUTE BOW')
enrich('35 42 184','LAUGH GIGGLE CHUCKLE GUFFAW GRIN')
enrich('36','HAPPY WINK')
enrich('39','SOOTHE COMFORT PAT')
enrich('44 45','SIGH SHRUG FROWN')
enrich('51','GREET WAVE HELLO HAIL')
enrich('66 136','SWEAT GASP')
enrich('71 73 149','SIGH SAD FROWN GROAN')
enrich('76 77 79 90 121','LOOK GASP AMAZE CURIOUS AWE SURPRISED')
enrich('80 171','PEER SHIVER SHUDDER NERVOUS')
enrich('102','COLD SHUDDER')
enrich('104','THIRSTY SIGH')
enrich('106 155 156','GAZE LOOK PONDER AWE AMAZE')
enrich('107','SIGH FROWN TIRED')
enrich('109','BLINK LOOK')
enrich('116 134','SALUTE NOD')
enrich('131 168 176 182','KNEEL PRAY BOW')
enrich('159','SMILE')
enrich('160','YW SMILE NOD')
enrich('165','THANK NOD')
enrich('167','THINK PONDER')
enrich('169 170','PRAY MOURN SIGH')
enrich('179','GRIN SIGH')
enrich('180','SMILE GRIN HAPPY')
enrich('4 5 26 34 114 115 116 134','CURTSEY')
enrich('7 8 10 13 37 38 41 48','BASHFUL SHY')
enrich('6 54','HIGHFIVE')
enrich('35 42 184 906','ROFL')
enrich('50 51','INTRODUCE')
enrich('14','DING')
enrich('159','AGREE')
enrich('164 165','COMMEND PRAISE HIGHFIVE')
enrich('39','ENCOURAGE')
enrich('76 77 90 121 905 1004 1006 1022 1038','WHOA')
enrich('66 136 907 1037','BREATH')
enrich('80 914 1009 1011 1012 1040','BADFEELING SUSPICIOUS')
enrich('914','SCARED')
enrich('917','BOGGLE DOUBT EYEBROW')
enrich('905 1011 1022 1044','SEARCH')
enrich('1045','BREATH')
enrich('901','GIGGLE LAUGH HAPPY GRIN CHEER CHUCKLE DANCE')
enrich('902 908','PROUD HAPPY VICTORY HUZZAH FLEX GRIN')
enrich('903','BOUNCE GASP GRIN SMILE LAUGH')
enrich('904','SIGH GAZE HAPPY SING SIT')
enrich('905','AMAZE GASP CURIOUS PEER PONDER AWE SURPRISED')
enrich('906','GRIN SMILE SNICKER GUFFAW')
enrich('907','SWEAT HAPPY')
enrich('909 910','SAD FROWN SIGH')
enrich('911 912','GROAN FROWN SIGH GROWL SHRUG MUTTER')
enrich('913','TIRED SIGH')
enrich('914','NERVOUS SHUDDER PEER')
enrich('915','PONDER THINK')
enrich('916','TWIDDLE SIGH FIDGET TAP')
enrich('25 27','FIDGET TAP THINK')
enrich('1014','SIGH THINK')
enrich('1001 1008','PEER')
enrich('1042','BREATH')
enrich('917','PUZZLE THINK PONDER BLINK')
enrich('1001 1007 1008 1013 1032','SING WHISTLE SMILE LOOK GAZE HAPPY')
enrich('1002 1028','SHUDDER')
enrich('1003 1019','SWEAT SIGH THIRSTY')
enrich('1004 1006 1038','GAZE PEER LOOK PONDER CURIOUS AWE AMAZE')
enrich('1005 1010 1041','FROWN SIGH COUGH')
enrich('1009 1011 1021 1040','LISTEN PEER NERVOUS SHIVER SHUDDER')
enrich('1012','SHIVER FROWN SIGH')
enrich('1014','WHISTLE SMILE LAUGH SIT DANCE')
enrich('1015','BOW')
enrich('1016','LOOK CURIOUS')
enrich('1017','SAD KNEEL')
enrich('1018','NOD LOOK')
enrich('1020','SING SMILE LOOK')
enrich('1022','PEER THINK CURIOUS')
enrich('1023','BLINK SIGH SMILE')
enrich('1026','TIRED SIGH BLINK GAZE')
enrich('1027','COUGH COLD')
enrich('1035 1036','LOOK LISTEN PEER')
enrich('1037','SWEAT TIRED')
enrich('1042','LOOK SMILE WHISTLE HAPPY')
enrich('1043','SIGH GAZE WHISTLE PONDER')
enrich('1044','WHISTLE GAZE SMILE AMAZE AWE PEER HAPPY SURPRISED THINK GRIN')
enrich('1045','TIRED YAWN WHISTLE GAZE LOOK THINK')
enrich('1046','SMILE SIGH YAWN LOOK WHISTLE SING PONDER PEER LISTEN BLINK FIDGET GAZE TWIDDLE TAP SCRATCH CHUCKLE THINK GRIN TIRED')
-- Extension pools share token verification and alias suppression. Only the
-- active level's pool is consulted, and only for this ambient context.
local leisure=extras[1046]
if leisure then
 leisure.variants={}
 for i,more in ipairs({
  'HAPPY GIGGLE LAUGH WINK BLUSH',
  'HAPPY GIGGLE LAUGH WINK CHEER GUFFAW CONFUSED SHRUG GASP SURPRISED HICCUP',
  'HAPPY GIGGLE LAUGH GUFFAW CONFUSED SHRUG GASP SURPRISED HICCUP BURP GROAN CRY BOGGLE PUZZLE ROFL',
 }) do
  local choice={}
  for _,token in ipairs(leisure.tokens) do include(choice,token) end
  for token in more:gmatch('%S+') do include(choice,token) end
  leisure.variants[i]=choice.tokens
 end
end
-- Only these entries are exposed by the existing settings provider. Hidden
-- opt-outs still participate until a user explicitly resets their owner.
local controls={visible={},bounds={emoteMin={1,10,3},emoteMax={1,20,8},emoteSocial={30,180,60},emoteMoodMinutes={1,20,5}}}
local function value(k)
 local limits=controls.bounds[k]
 local n=tonumber(db(k))
 if not n or n~=n then n=limits[3] end
 n=math.min(limits[2],math.max(limits[1],math.floor(n+.5)))
 if k=='emoteMax' then return math.max(n,value('emoteMin')) end
 return n
end
controls.value=value
local rest={[25]=true,[29]=true,[107]=true,[109]=true}
local function restOn()
 local a=db('Settings')
 if a and rawget(a,'emoteRest')~=nil then return a.emoteRest end
 if type(ConsolePortSettings)=='table' and rawget(ConsolePortSettings,'emoteRest')~=nil then return ConsolePortSettings.emoteRest end
 return db('emoteGroup7')
end
local function owner(id,x)
 if x.group==7 then return rest[id] and 'emoteRest' or 'emoteSurroundings' end
 if x.group==4 or x.group==5 then return 'emoteProgress' end
 return 'emoteGroup'..x.group
end
function controls.enabled(id,x)
 if not db(x.key) then return false end
 if rest[id] then return restOn() end
 if id==130 and not db('emoteGroup1') then return false end
 if not db('emoteGroup'..x.group) then return false end
 return db(x.owner)
end
for id,x in pairs(book) do x.owner=owner(id,x) end
local function write(k,v)
 local a=db('Settings')
 if a and rawget(a,k)~=v then db('Settings/'..k,v) end
end
-- These preferences live beside the character personality, even when
-- the ordinary addon settings are shared across characters.
local modifiers={emoteMemory='memoryEnabled',emoteRhythm='rhythmEnabled',emoteAdapt='adaptEnabled',emoteIntoxication='intoxicationEnabled'}
local habits={
 {'Musical','Prefer singing and whistling on peaceful journeys.','SING WHISTLE'},
 {'Religious','Prefer reverent gestures in sacred places and solemn moments.','PRAY BOW MOURN'},
 {'Curious','Look around and ponder discoveries.','PEER LOOK SEARCH PONDER CURIOUS GASP AMAZE AWE THINK'},
 {'Disciplined','Acknowledge preparation with composure and respect.','SALUTE READY NOD BOW'},
 {'Sociable','Prefer warm greetings and acknowledgments.','WAVE HELLO SMILE THANK GREET WELCOME HAIL HIGHFIVE'},
 {'Superstitious','Favor quiet rituals in sacred places and watchful preparation.','PRAY LISTEN PEER NERVOUS'},
 {'Studious','Prefer study and reflection during suitable quiet moments.','READ THINK PONDER CURIOUS'},
 {'Cheerful','Favor upbeat responses to good news and peaceful surroundings.','SMILE LAUGH SING CHEER HAPPY GIGGLE GRIN'},
 {'Restless','Fidget or tap while waiting.','FIDGET TAP TWIDDLE'},
 {'Sleepy','Prefer tired gestures late at night or after long adventures.','YAWN TIRED SIGH'},
}
controls.habits=habits
local function activeHabit(i)
 local h=character().habits
 return type(h)=='table' and h[habits[i][1]]==true
end
controls.selected=activeHabit
local function toggleHabit(i)
 local a=character()
 if type(a.habits)~='table' then a.habits={} end
 local name=habits[i][1]
 a.habits[name]=not activeHabit(i) or nil
 if not next(a.habits) then a.habits=nil end
 if controls.onIdentity then controls.onIdentity('habits') end
end
function controls.menu(owner)
 if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
 return MenuUtil.CreateContextMenu(owner,function(_,root)
  for i,info in ipairs(habits) do
   local index=i
   local box=root:CreateCheckbox(info[1],function()return activeHabit(index)end,function()toggleHabit(index)end)
   if box.SetTooltip then box:SetTooltip(function(tip)
    tip:SetText(info[1]);tip:AddLine(info[2],1,1,1,true)
   end) end
  end
 end)
end
function controls.confirm()
 local scope=character()
 return CPAPI.Popup('ConsolePort_ResetImmersionMemory',{
  text="Clear this character's remembered places and encounters? Habits, personality, daily rhythm and VR Journal will be kept.",
  button1=ACCEPT,button2=CANCEL,hideOnEscape=true,
  OnAccept=function()
   if scope~=character() then return end
   scope.memory=nil
   if controls.onIdentity then controls.onIdentity('reset') end
  end,
 })
end
local function read(k)
 if modifiers[k] then return character()[modifiers[k]]~=false end
 if controls.bounds[k] then return value(k) end
 if k=='emoteRest' then return restOn() end
 if k=='emoteProgress' then return db(k) and (db('emoteGroup4') or db('emoteGroup5')) end
 if k=='emoteSurroundings' then return db(k) and (db('emoteEnv') or db('emoteGroup7')) end
 return db(k)
end
local function finish(k)
 db:TriggerEvent('Settings/'..k,read(k))
 if k=='emoteMin' then db:TriggerEvent('Settings/emoteMax',value('emoteMax')) end
 controls.editing=nil
 if controls.changed then controls.changed() end
end
local function restore(k)
 controls.editing=true
 if k=='immersiveEmotes' then
  for _,key in ipairs({'Variation','Personality','Familiarity','Mood','Evolution','Intensity','Spontaneous','Travel'}) do write('emote'..key,true) end
  write('emoteGlobal',10)
 else
  if k=='emoteProgress' then write('emoteGroup4',true);write('emoteGroup5',true);write('emoteQuality',4)
  elseif k=='emoteGroup8' then write('emoteSkill',75);write('emoteSale',100)
  elseif k=='emoteRest' then write('emoteIdle',60);write('emoteTavern',30);write('emoteEnvironment',300)
  elseif k=='emoteSurroundings' then
   write('emoteRest',restOn())
   for _,key in ipairs({'Env','Group7','Nature','Settlement','Time','Weather','Activity','Neutral'}) do
    if var['emote'..key] then write('emote'..key,true) end
   end
   write('emoteEnvironment',300)
   for _,x in pairs(surroundings) do write(x.key,true) end
  elseif k=='emoteGroup3' then write('emoteCritical',10) end
  for _,x in pairs(book) do if x.owner==k then write(x.key,true) end end
  write(k,true)
 end
 finish(k)
end
local function edit(k,v)
 if modifiers[k] then
  if type(v)=='boolean' then character()[modifiers[k]]=v else character()[modifiers[k]]=nil end
  finish(k)
  return
 end
 if controls.bounds[k] then
  local t=controls.bounds[k]
  v=tonumber(v)
  v=v and v==v and math.max(t[1],math.min(t[2],math.floor(v+.5))) or t[3]
  if k=='emoteMax' then v=math.max(v,value('emoteMin')) end
 elseif type(v)~='boolean' then return end
 controls.editing=true
 if k=='emoteMin' and value('emoteMax')<v then write('emoteMax',v) end
 if k=='emoteSurroundings' and v and not db('emoteEnv') and not db('emoteGroup7') then write('emoteEnv',true) end
 if k=='emoteProgress' and v and not db('emoteGroup4') and not db('emoteGroup5') then
  write('emoteGroup4',true);write('emoteGroup5',true)
 end
 write(k,v)
 finish(k)
end
controls.registry=setmetatable({
 RegisterCallback=registry.RegisterCallback,UnregisterCallback=registry.UnregisterCallback,
},{__call=function(_,path,...)
 local key=path:match('^Settings/(.+)$') or path
 if select('#',...)>0 then return edit(key,...) end
 return read(key)
end})
local function show(key,name,desc,section,position)
 local f=var[key]
 if not f then toggle(key,true,name,desc);f=var[key] end
 f.head,f.sort,f.name,f.desc=section,position,name,desc
 controls.visible[key]=true
 if not controls.bounds[key] and not modifiers[key] then
  f.resetExpression=function()restore(key)end
  if key~='immersiveEmotes' then
   f.desc=f.desc..' Previous individual choices are kept. Right-click or use the controller reset action to enable all available reactions in this category.'
  end
 end
end
show('immersiveEmotes','Enable Immersive Emotes','Enable automatic reactions. Reset here to restore automatic variation, mood, familiarity, spontaneous scheduling and travel without changing category switches.','General',1)
personality.head,personality.sort='General',2
show('emoteMemory','Character Memory','Remember places and significant outcomes locally for this character. Disabling pauses new memories and their influence.','General',4)
show('emoteRhythm','Daily Rhythm','Let activity, recovery and realm time subtly affect expression choices.','General',5)
show('emoteAdapt','Environmental Adaptation','Temporarily favor reactions to changes in verified surroundings. Requires Environmental & Day/Night.','General',6)
show('emoteIntoxication','Immersive Intoxication','Characters become more expressive while intoxicated, gradually returning to normal as they sober up.','General',8)
local categories={
 {'emoteGroup1','Social Interactions','Friendly responses and solo buff thanks. A sender can be thanked for buffs once in five minutes.'},
 {'emoteGroup2','Group & Guild','Group changes, teamwork and guild reactions.'},
 {'emoteGroup3','Combat & PvP','Low mana, combat results, preparation and confirmed match starts.'},
 {'emoteProgress','Questing & Progression','Quest milestones, collections, reputation and leveling.'},
 {'emoteGroup6','Exploration & Travel','Discoveries and travel milestones.'},
 {'emoteGroup8','Economy & Professions','Trades, crafting, sales and profession progress.'},
 {'emoteGroup9','Class Immersion','Reactions appropriate to the current class.'},
 {'emoteSurroundings','Environmental & Day/Night','Places, climate, weather and in-game time. Includes location-based idle responses.'},
 {'emotePositive','Positive Spontaneous Expressions','Allow occasional upbeat mood expressions.'},
 {'emoteNegative','Negative Spontaneous Expressions','Allow occasional subdued mood expressions.'},
 {'emoteTaxi','Taxi Flight Expressions','Use an earlier opportunity on a confirmed taxi flight. No posture changes.'},
 {'emoteRest','Resting & AFK','Inactivity, injury at rest, going away and returning.'},
}
for i,row in ipairs(categories) do show(row[1],row[2],row[3],'Expression Categories',i) end
local adaptive='Base minutes. Multiple distinct contexts can shorten this interval, normally no lower than one minute. Intoxication scales these preferences down to a minimum of 20 seconds. Taxi journeys have an earlier first opportunity.'
show('emoteMin','Minimum spontaneous interval (min)',adaptive,'Timing',1)
show('emoteMax','Maximum spontaneous interval (min)',adaptive,'Timing',2)
show('emoteSocial','Social response cooldown (sec)','Per player. Buff gratitude always keeps its five-minute protection.','Timing',3)
show('emoteMoodMinutes','Mood duration (min)','Duration of new moods before returning to neutral.','Timing',4)
CPAPI.EmoteControls=controls
ConsolePort:AddVariables(var)
env.EmotePlan={entries=book,controls=controls,extras=extras,transport=transport,sites=surroundings,migrate=migrate,forms=forms,settings=var,class=class,pools=idle,personality=registry,character=character}
