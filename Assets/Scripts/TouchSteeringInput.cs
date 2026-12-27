using UnityEngine;
using UnityEngine.EventSystems;

public sealed class TouchSteeringInput : MonoBehaviour, IPointerDownHandler, IPointerUpHandler, IDragHandler
{
    [SerializeField] private WormController worm;
    [SerializeField] private RectTransform steeringArea;
    [SerializeField] private float boostThreshold = 0.72f;
    private Vector2 pointer;
    private bool pressed;

    public void OnPointerDown(PointerEventData eventData) { pressed = true; UpdatePointer(eventData); }
    public void OnDrag(PointerEventData eventData) { UpdatePointer(eventData); }
    public void OnPointerUp(PointerEventData eventData)
    {
        pressed = false;
        if (worm != null) worm.SetInput(0f, false);
    }

    private void UpdatePointer(PointerEventData eventData)
    {
        if (steeringArea == null) return;
        RectTransformUtility.ScreenPointToLocalPointInRectangle(
            steeringArea, eventData.position, eventData.pressEventCamera, out pointer);
        float halfWidth = Mathf.Max(1f, steeringArea.rect.width * 0.5f);
        float steer = Mathf.Clamp(pointer.x / halfWidth, -1f, 1f);
        bool boost = pointer.y > steeringArea.rect.height * boostThreshold;
        if (worm != null) worm.SetInput(steer, pressed && boost);
    }
}
