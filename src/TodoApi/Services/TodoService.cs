using TodoApi.Models;

namespace TodoApi.Services;

public interface ITodoService
{
    IEnumerable<Todo> GetAll();
    Todo? GetById(int id);
    Todo Create(CreateTodoDto dto);
    Todo? Update(int id, UpdateTodoDto dto);
    bool Delete(int id);
}

public class TodoService : ITodoService
{
    private readonly List<Todo> _todos = new();
    private int _nextId = 1;

    public IEnumerable<Todo> GetAll() => _todos;

    public Todo? GetById(int id) => _todos.FirstOrDefault(t => t.Id == id);

    public Todo Create(CreateTodoDto dto)
    {
        var todo = new Todo
        {
            Id = _nextId++,
            Title = dto.Title
        };
        _todos.Add(todo);
        return todo;
    }

    public Todo? Update(int id, UpdateTodoDto dto)
    {
        var todo = GetById(id);
        if (todo is null) return null;

        todo.Title = dto.Title;
        todo.IsCompleted = dto.IsCompleted;
        return todo;
    }

    public bool Delete(int id)
    {
        var todo = GetById(id);
        if (todo is null) return false;

        _todos.Remove(todo);
        return true;
    }
}
