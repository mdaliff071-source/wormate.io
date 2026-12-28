using System.Collections.Generic;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

public sealed class OfflineGameBootstrap : MonoBehaviour
{
    private static readonly Color[] Skins = {
        new Color(0.10f,0.82f,0.42f), new Color(0.18f,0.58f,1f),
        new Color(1f,0.48f,0.12f), new Color(0.82f,0.28f,0.88f),
        new Color(1f,0.78f,0.12f), new Color(0.12f,0.82f,0.86f)
    };
    private static Sprite circleSprite;
    private static Sprite squareSprite;
    private static Sprite[] artSprites;
    private static Sprite polygonHeadSprite;
    private static Sprite polygonBodySprite;
    private static OfflineGameBootstrap instance;
    private Canvas canvas;
    private Text status;
    private int selectedSkin;
    private WormController player;
    private bool playing;
    private readonly List<GameObject> worldObjects = new List<GameObject>();
    private Image[] skinImages;
    private RectTransform[] skinRects;

    private void Awake()
    {
        if (instance != null && instance != this) { Destroy(gameObject); return; }
        instance = this;
        DontDestroyOnLoad(gameObject);
        Application.targetFrameRate = 60;
        Screen.orientation = ScreenOrientation.LandscapeLeft;
        LoadArt();
        EnsureCamera();
        EnsureEventSystem();
        BuildMenu();
    }

    private void LoadArt()
    {
        Texture2D sheet = Resources.Load<Texture2D>("GameArt/sprite_sheet");
        if (sheet != null) {
            // Skip source row 0: those are pre-rendered 3D worm heads.
            // Keep only food, fruit/rewards and effect icons from rows 1-3.
            artSprites = new Sprite[12];
            int cellW = sheet.width / 4, cellH = sheet.height / 4;
            for (int i = 0; i < 12; i++) {
                int sourceRow = (i / 4) + 1;
                int col = i % 4;
                artSprites[i] = Sprite.Create(sheet,
                    new Rect(col * cellW, sheet.height - (sourceRow + 1) * cellH, cellW, cellH),
                    new Vector2(.5f,.5f), 128f);
                artSprites[i].name = "FoodEffect_" + i;
            }
        } else {
            Debug.LogWarning("GameArt sprite_sheet.png missing; using procedural art.");
        }
        polygonHeadSprite = MakePolygonSprite(new Vector2[] {
            new Vector2(32,62), new Vector2(52,43), new Vector2(57,25),
            new Vector2(48,8), new Vector2(32,2), new Vector2(16,8),
            new Vector2(7,25), new Vector2(12,43)
        });
        polygonBodySprite = MakePolygonSprite(new Vector2[] {
            new Vector2(32,62), new Vector2(55,50), new Vector2(62,32),
            new Vector2(55,14), new Vector2(32,2), new Vector2(9,14),
            new Vector2(2,32), new Vector2(9,50)
        });
    }

    private Sprite MakePolygonSprite(Vector2[] points)
    {
        const int size = 64;
        var tex = new Texture2D(size,size,TextureFormat.RGBA32,false);
        tex.filterMode = FilterMode.Bilinear;
        var pixels = new Color[size*size];
        for (int y=0;y<size;y++) for (int x=0;x<size;x++) {
            bool inside = false;
            for (int i=0,j=points.Length-1;i<points.Length;j=i++) {
                Vector2 a=points[i], b=points[j];
                if (((a.y>y)!=(b.y>y)) &&
                    (x < (b.x-a.x)*(y-a.y)/(b.y-a.y+0.0001f)+a.x)) inside=!inside;
            }
            if (inside) {
                float edge = Mathf.Min(x, y, size-1-x, size-1-y);
                pixels[y*size+x] = edge < 2 ? new Color(.08f,.12f,.16f,1) : Color.white;
            } else pixels[y*size+x]=Color.clear;
        }
        tex.SetPixels(pixels); tex.Apply();
        return Sprite.Create(tex,new Rect(0,0,size,size),new Vector2(.5f,.5f),64);
    }

    private void EnsureCamera()
    {
        Camera cam = Camera.main;
        if (cam == null) {
            var go = new GameObject("Main Camera");
            go.tag = "MainCamera";
            cam = go.AddComponent<Camera>();
        }
        cam.orthographic = true;
        cam.orthographicSize = 8f;
        cam.transform.position = new Vector3(0,0,-10);
        cam.backgroundColor = new Color(0.055f,0.12f,0.17f);
    }

    private void EnsureEventSystem()
    {
        if (FindObjectOfType<EventSystem>() != null) return;
        var go = new GameObject("EventSystem");
        go.AddComponent<EventSystem>();
        go.AddComponent<StandaloneInputModule>();
    }

    private Sprite Square()
    {
        if(squareSprite!=null)return squareSprite;
        var tex=new Texture2D(4,4,TextureFormat.RGBA32,false);
        var pixels=new Color[16];
        for(int i=0;i<pixels.Length;i++)pixels[i]=Color.white;
        tex.SetPixels(pixels); tex.Apply();
        squareSprite=Sprite.Create(tex,new Rect(0,0,4,4),new Vector2(.5f,.5f),4);
        return squareSprite;
    }

    private Sprite Circle()
    {
        if (circleSprite != null) return circleSprite;
        const int size = 64;
        var tex = new Texture2D(size,size,TextureFormat.RGBA32,false);
        tex.filterMode = FilterMode.Bilinear;
        var pixels = new Color[size*size];
        for (int y=0;y<size;y++) for (int x=0;x<size;x++) {
            float d = Vector2.Distance(new Vector2(x,y),new Vector2(31.5f,31.5f));
            pixels[y*size+x] = d < 29 ? Color.white : Color.clear;
        }
        tex.SetPixels(pixels); tex.Apply();
        circleSprite = Sprite.Create(tex,new Rect(0,0,size,size),new Vector2(.5f,.5f),64);
        return circleSprite;
    }

    private void ClearWorld()
    {
        foreach (var obj in worldObjects) if (obj != null) Destroy(obj);
        worldObjects.Clear();
        playing = false;
    }

    private void BuildCanvas()
    {
        if (canvas != null) Destroy(canvas.gameObject);
        var go = new GameObject("Game UI",typeof(RectTransform),typeof(Canvas),typeof(CanvasScaler),typeof(GraphicRaycaster));
        canvas = go.GetComponent<Canvas>(); canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        var scaler = go.GetComponent<CanvasScaler>(); scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1280,720);
    }

    private Text MakeText(string value, Vector2 pos, Vector2 size, int fontSize, Color color)
    {
        var go = new GameObject("Text",typeof(RectTransform),typeof(Text));
        go.transform.SetParent(canvas.transform,false);
        var rt=go.GetComponent<RectTransform>(); rt.anchorMin=rt.anchorMax=new Vector2(.5f,.5f); rt.anchoredPosition=pos; rt.sizeDelta=size;
        var t=go.GetComponent<Text>(); t.text=value; t.font=Resources.GetBuiltinResource<Font>("Arial.ttf");
        t.fontSize=fontSize; t.color=color; t.alignment=TextAnchor.MiddleCenter; t.resizeTextForBestFit=true;
        return t;
    }

    private Button MakeButton(string label, Vector2 pos, Vector2 size, UnityEngine.Events.UnityAction action, Color tint)
    {
        var go=new GameObject(label+" Button",typeof(RectTransform),typeof(Image),typeof(Button));
        go.transform.SetParent(canvas.transform,false);
        var rt=go.GetComponent<RectTransform>(); rt.anchorMin=rt.anchorMax=new Vector2(.5f,.5f); rt.anchoredPosition=pos; rt.sizeDelta=size;
        var image=go.GetComponent<Image>(); image.color=tint;
        var button=go.GetComponent<Button>(); button.targetGraphic=image; button.onClick.AddListener(action);
        var text=MakeText(label,pos,size,30,Color.white); text.transform.SetParent(go.transform,false);
        var tr=text.GetComponent<RectTransform>(); tr.anchorMin=Vector2.zero; tr.anchorMax=Vector2.one; tr.offsetMin=tr.offsetMax=Vector2.zero; tr.anchoredPosition=Vector2.zero; tr.sizeDelta=Vector2.zero;
        return button;
    }

    private void BuildMenu()
    {
        ClearWorld(); BuildCanvas();
        MakeText("WORM ARENA",new Vector2(0,190),new Vector2(700,100),64,Color.white);
        MakeText("OFFLINE • SURVIVE • GROW",new Vector2(0,120),new Vector2(700,55),24,new Color(.65f,.86f,.92f));
        MakeButton("PLAY",new Vector2(0,-25),new Vector2(300,90),BuildSkinSelect,new Color(.08f,.58f,.35f));
        MakeText("Offline mode  |  Bots included",new Vector2(0,-125),new Vector2(600,45),22,Color.white);
        if (artSprites != null && artSprites.Length > 0) {
            var art = new GameObject("Menu Worm Art"); art.transform.SetParent(canvas.transform,false);
            var rt=art.AddComponent<RectTransform>(); rt.anchorMin=rt.anchorMax=new Vector2(.5f,.5f); rt.anchoredPosition=new Vector2(0,-235); rt.sizeDelta=new Vector2(140,100);
            var image=art.AddComponent<Image>(); image.sprite=polygonHeadSprite; image.color=Skins[selectedSkin]; image.preserveAspect=true;
        }
    }

    private void BuildSkinSelect()
    {
        BuildCanvas();
        MakeText("CHOOSE YOUR SKIN",new Vector2(0,220),new Vector2(700,80),48,Color.white);
        skinImages=new Image[Skins.Length];
        skinRects=new RectTransform[Skins.Length];
        for(int i=0;i<Skins.Length;i++) {
            int index=i;
            var b=MakeButton((i+1).ToString(),new Vector2(-300+i*120,65),new Vector2(90,90),()=>{selectedSkin=index; RefreshSkinButtons();},Skins[i]);
            b.name="Skin "+(i+1);
            skinImages[i]=b.GetComponent<Image>();
            skinRects[i]=b.GetComponent<RectTransform>();
        }
        RefreshSkinButtons();
        MakeText("Selected skin",new Vector2(0,-30),new Vector2(300,40),22,Color.white);
        MakeButton("PLAY",new Vector2(0,-145),new Vector2(300,90),StartOfflineGame,new Color(.08f,.58f,.35f));
        MakeButton("BACK",new Vector2(-470,-285),new Vector2(180,60),BuildMenu,new Color(.25f,.32f,.4f));
    }

    private void RefreshSkinButtons()
    {
        if(skinImages==null)return;
        for(int i=0;i<skinImages.Length;i++) if(skinImages[i]!=null)
            { skinImages[i].color=i==selectedSkin?Skins[i]:Skins[i]*.58f; if(skinRects[i]!=null)skinRects[i].localScale=Vector3.one*(i==selectedSkin?1.12f:1f); }
    }

    private GameObject MakeDot(string name, Vector2 pos, float scale, Color color)
    {
        var go=new GameObject(name); worldObjects.Add(go); go.transform.position=pos; go.transform.localScale=Vector3.one*scale;
        var sr=go.AddComponent<SpriteRenderer>(); sr.sprite=Circle(); sr.color=color;
        if (name == "Food" && artSprites != null) {
            sr.sprite=artSprites[Random.Range(0,8)];
            sr.color=Color.white;
        }
        return go;
    }

    private Transform CreateSegmentPrefab(Color color)
    {
        var go=new GameObject("Body Segment Template");
        worldObjects.Add(go);
        go.hideFlags=HideFlags.HideInHierarchy;
        var sr=go.AddComponent<SpriteRenderer>(); sr.sprite=polygonBodySprite != null ? polygonBodySprite : Circle(); sr.color=color;
        go.transform.localScale=Vector3.one*.46f;
        go.SetActive(false);
        return go.transform;
    }

    private WormController SpawnWorm(string label, Vector2 pos, Color color, bool isPlayer)
    {
        var go=new GameObject(label); worldObjects.Add(go); go.transform.position=pos;
        MakeDotChild(go.transform,label+" Head",.62f,color);
        MakeDotChildAt(go.transform,label+" Left Eye",.13f,Color.white,new Vector2(-.13f,.15f));
        MakeDotChildAt(go.transform,label+" Right Eye",.13f,Color.white,new Vector2(.13f,.15f));
        MakeDotChildAt(go.transform,label+" Left Pupil",.055f,new Color(.04f,.08f,.1f),new Vector2(-.13f,.18f));
        MakeDotChildAt(go.transform,label+" Right Pupil",.055f,new Color(.04f,.08f,.1f),new Vector2(.13f,.18f));
        var rb=go.AddComponent<Rigidbody2D>(); rb.gravityScale=0; rb.constraints=RigidbodyConstraints2D.None;
        var collider=go.AddComponent<CircleCollider2D>(); collider.radius=.42f;
        var worm=go.AddComponent<WormController>();
        var prefab=CreateSegmentPrefab(color);
        worm.Configure(prefab, isPlayer?9:6);
        if(!isPlayer) go.AddComponent<OfflineBotAI>();
        else player=worm;
        return worm;
    }

    private void MakeDotChild(Transform parent,string name,float scale,Color color)
    {
        var go=new GameObject(name); go.transform.SetParent(parent,false); go.transform.localScale=Vector3.one*scale;
        var sr=go.AddComponent<SpriteRenderer>();
        bool isHead=name.EndsWith("Head");
        sr.sprite=isHead && polygonHeadSprite!=null ? polygonHeadSprite : Circle();
        sr.color=color;
        if (isHead) go.transform.localScale=Vector3.one*(scale*1.3f);
    }

    private void MakeDotChildAt(Transform parent,string name,float scale,Color color,Vector2 localPosition)
    {
        var go=new GameObject(name); go.transform.SetParent(parent,false);
        go.transform.localPosition=localPosition; go.transform.localScale=Vector3.one*scale;
        var sr=go.AddComponent<SpriteRenderer>(); sr.sprite=Circle(); sr.color=color;
    }

    private void StartOfflineGame()
    {
        ClearWorld(); playing=true; BuildCanvas();
        var cam=Camera.main; cam.orthographicSize=9f;
        var floor=MakeDot("Arena Floor",Vector2.zero,1f,new Color(.08f,.23f,.25f));
        floor.GetComponent<SpriteRenderer>().sprite=Square(); floor.transform.localScale=new Vector3(38,38,1);
        for(int i=0;i<150;i++) {
            Vector2 p=Random.insideUnitCircle*17f;
            var food=MakeDot("Food",p,Random.Range(.12f,.18f),new Color(Random.Range(.65f,1f),Random.Range(.45f,1f),.18f));
            var foodCollider=food.AddComponent<CircleCollider2D>(); foodCollider.radius=.65f;
            food.AddComponent<FoodPellet>();
        }
        var boundary=new GameObject("Arena Boundary");
        var edge=boundary.AddComponent<EdgeCollider2D>();
        edge.points=new Vector2[]{new Vector2(-19,-19),new Vector2(19,-19),new Vector2(19,19),new Vector2(-19,19),new Vector2(-19,-19)};
        worldObjects.Add(boundary);
        SpawnWorm("Player",Vector2.zero,Skins[selectedSkin],true);
        for(int i=0;i<5;i++) {
            Vector2 p=Random.insideUnitCircle*11f;
            SpawnWorm("Bot "+(i+1),p,Skins[(selectedSkin+i+1)%Skins.Length],false);
        }
        var controller=cam.GetComponent<OfflineTouchControls>();
        if(controller==null) controller=cam.gameObject.AddComponent<OfflineTouchControls>();
        controller.SetPlayer(player);
        var follow=cam.GetComponent<FollowCamera2D>();
        if(follow==null) follow=cam.gameObject.AddComponent<FollowCamera2D>();
        follow.SetTarget(player.transform);
        MakeText("OFFLINE MATCH  •  5 BOTS",new Vector2(-260,315),new Vector2(600,45),22,Color.white);
        status=MakeText("SCORE 0",new Vector2(470,315),new Vector2(300,45),22,Color.white);
        MakeText("DRAG TO STEER  •  TOP EDGE TO BOOST",new Vector2(0,-325),new Vector2(700,38),18,new Color(.8f,.9f,.92f));
        MakeButton("MENU",new Vector2(-540,300),new Vector2(150,58),BuildMenu,new Color(.22f,.28f,.35f));
    }

    private void Update()
    {
        if(!playing) return;
        if(status!=null && player!=null) status.text="SCORE "+((player.Length-10)*10)+"  •  LENGTH "+player.Length;
    }
}