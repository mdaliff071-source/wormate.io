using UnityEngine;

[RequireComponent(typeof(WormController))]
public sealed class OfflineBotAI : MonoBehaviour
{
    private WormController worm;
    private float changeAt;
    private float steer;
    private bool boost;
    private void Awake(){worm=GetComponent<WormController>(); PickDirection();}
    private void Update()
    {
        if(Time.time>=changeAt)PickDirection();
        // Bots wander around the arena and periodically change course.
        worm.SetInput(steer,boost);
    }
    private void PickDirection()
    {
        steer=Random.Range(-.65f,.65f);
        boost=Random.value<.12f;
        changeAt=Time.time+Random.Range(1.1f,2.8f);
    }
}
