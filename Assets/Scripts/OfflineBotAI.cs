using UnityEngine;

[RequireComponent(typeof(WormController))]
public sealed class OfflineBotAI : MonoBehaviour
{
    private WormController worm;
    private float nextThink;
    private Vector2 target;
    private bool boost;

    private void Awake(){worm=GetComponent<WormController>(); ChooseTarget();}

    private void Update()
    {
        if(Time.time>=nextThink || Vector2.Distance(transform.position,target)<2f) ChooseTarget();
        Vector2 desired=(target-(Vector2)transform.position).normalized;
        float angle=Vector2.SignedAngle(worm.Forward,desired);
        worm.SetInput(Mathf.Clamp(angle/85f,-1f,1f),boost && Mathf.Abs(angle)<35f);
    }

    private void ChooseTarget()
    {
        // Prefer nearby food so bots visibly explore and collect pellets.
        GameObject[] foods=GameObject.FindGameObjectsWithTag("Untagged");
        float best=18f;
        Vector2 chosen=Random.insideUnitCircle*14f;
        foreach(GameObject food in foods)
        {
            if(food==null || food.name!="Food") continue;
            float distance=Vector2.Distance(transform.position,food.transform.position);
            if(distance<best){best=distance;chosen=food.transform.position;}
        }
        target=chosen;
        boost=Random.value<.18f;
        nextThink=Time.time+Random.Range(1.2f,2.4f);
    }
}
