using UnityEngine;

public sealed class FollowCamera2D : MonoBehaviour
{
    [SerializeField] private Transform target;
    [SerializeField] private float smoothTime = 0.16f;
    [SerializeField] private float baseOrthographicSize = 7f;
    [SerializeField] private float sizePerSegment = 0.018f;
    private Vector3 velocity;

    private void LateUpdate()
    {
        if (target == null) return;
        Vector3 destination = new Vector3(target.position.x, target.position.y, transform.position.z);
        transform.position = Vector3.SmoothDamp(transform.position, destination, ref velocity, smoothTime);

        Camera cameraComponent = GetComponent<Camera>();
        WormController worm = target.GetComponent<WormController>();
        if (cameraComponent != null && worm != null)
            cameraComponent.orthographicSize = Mathf.Lerp(cameraComponent.orthographicSize,
                baseOrthographicSize + worm.Length * sizePerSegment, Time.deltaTime * 3f);
    }

    public void SetTarget(Transform newTarget) { target = newTarget; }
}
