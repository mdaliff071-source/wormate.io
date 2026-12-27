using UnityEngine;

public sealed class OfflineTouchControls : MonoBehaviour
{
    private WormController player;
    public void SetPlayer(WormController target){player=target;}
    private void Update()
    {
        if(player==null)return;
        if(Input.touchCount>0){
            var touch=Input.GetTouch(0);
            Vector3 world=Camera.main.ScreenToWorldPoint(new Vector3(touch.position.x,touch.position.y,10));
            Vector2 desired=((Vector2)world-(Vector2)player.transform.position).normalized;
            float angle=Vector2.SignedAngle(player.Forward,desired);
            player.SetInput(Mathf.Clamp(angle/75f,-1,1),touch.position.y>Screen.height*.78f);
        } else if(Input.GetMouseButton(0)){
            Vector3 world=Camera.main.ScreenToWorldPoint(new Vector3(Input.mousePosition.x,Input.mousePosition.y,10));
            Vector2 desired=((Vector2)world-(Vector2)player.transform.position).normalized;
            float angle=Vector2.SignedAngle(player.Forward,desired);
            player.SetInput(Mathf.Clamp(angle/75f,-1,1),Input.mousePosition.y>Screen.height*.78f);
        } else player.SetInput(0,false);
    }
}
