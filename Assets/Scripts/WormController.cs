using System.Collections.Generic;
using UnityEngine;

[RequireComponent(typeof(Rigidbody2D))]
public sealed class WormController : MonoBehaviour
{
    [SerializeField] private float moveSpeed=4.5f;
    [SerializeField] private float turnSpeed=220f;
    [SerializeField] private float boostMultiplier=1.35f;
    [SerializeField] private Transform bodySegmentPrefab;
    [SerializeField] private int startingSegments=8;
    [SerializeField] private float segmentSpacing=.28f;
    [SerializeField] private float followTightness=18f;
    private readonly List<Transform> segments=new List<Transform>();
    private readonly List<Vector3> path=new List<Vector3>();
    private Rigidbody2D body;
    private float steering;
    private bool boosting;
    private const int MaxPathPoints=1400;
    public int Length=>segments.Count+1;
    public Vector2 Forward=>Quaternion.Euler(0,0,body!=null?body.rotation:transform.eulerAngles.z)*Vector2.up;

    private void Awake()
    {
        body=GetComponent<Rigidbody2D>(); body.gravityScale=0; body.constraints=RigidbodyConstraints2D.None;
        body.interpolation=RigidbodyInterpolation2D.Interpolate; path.Add(transform.position);
        for(int i=0;i<startingSegments;i++) AddSegment();
    }
    public void Configure(Transform prefab,int count)
    {
        bodySegmentPrefab=prefab; startingSegments=count;
        if(body!=null && segments.Count==0)
        {
            path.Clear();
            float pathStep=segmentSpacing*.42f;
            for(int i=0;i<count*3+8;i++)
                path.Add(transform.position-(Vector3)(Forward*(i*pathStep)));
            for(int i=0;i<count;i++) AddSegment();
            FollowBody();
        }
    }
    public void SetInput(float horizontal,bool boost){steering=Mathf.Clamp(horizontal,-1,1);boosting=boost;}
    public void AddSegment()
    {
        if(bodySegmentPrefab==null)return;
        var segment=Instantiate(bodySegmentPrefab,transform.position,Quaternion.identity);
        segment.gameObject.SetActive(true); segment.SetParent(null); segments.Add(segment);
    }
    private void FixedUpdate()
    {
        float speed=moveSpeed*(boosting?boostMultiplier:1);
        body.MoveRotation(body.rotation-steering*turnSpeed*Time.fixedDeltaTime);
        body.MovePosition(body.position+Forward*speed*Time.fixedDeltaTime);
        RecordPath(); FollowBody();
    }
    private void RecordPath()
    {
        if(path.Count==0||Vector3.Distance(path[0],transform.position)>segmentSpacing*.42f){
            path.Insert(0,transform.position); if(path.Count>MaxPathPoints)path.RemoveAt(path.Count-1);
        }
    }
    private void FollowBody()
    {
        float step=segmentSpacing*.42f;
        for(int i=0;i<segments.Count;i++){
            int index=Mathf.Min(Mathf.RoundToInt((i+1)*segmentSpacing/step),path.Count-1);
            float t=1-Mathf.Exp(-followTightness*Time.fixedDeltaTime);
            segments[i].position=Vector3.Lerp(segments[i].position,path[index],t);
        }
    }
    private void OnDestroy(){foreach(var s in segments)if(s!=null)Destroy(s.gameObject);}
}
