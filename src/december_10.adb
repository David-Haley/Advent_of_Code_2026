with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Vectors;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Containers.Synchronized_Queue_Interfaces;
with Ada.Containers.Unbounded_Synchronized_Queues;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_10 is

   type Mine_Elements is (Crystal, Path, Shelter);

   subtype Ordinates is Natural; -- Provides a guard band one element wide.
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   function "<" (Left, Right : Coordinates) return Boolean is
      (Left.X < Right.X or else (Left.X = Right.X and then Left.Y < Right.Y));

   package Mine_Maps is new
     Ada.Containers.Ordered_Maps (Coordinates, Mine_Elements);
   use Mine_Maps;

   package Coordinste_Sets is new Ada.Containers.Ordered_Sets (Coordinates);
   use Coordinste_Sets;

   subtype Distances is Natural;

   pragma Warnings (Off, "*not referenced*");
   type Directions is (Up, Down, Left, Right);
   pragma Warnings (Off, "*not referenced*");
   subtype Offset_Ordinates is Integer range -1 .. 1;
   type Offset_Coordinates is record
      X, Y : Offset_Ordinates;
   end record; -- Offset_Coordinates
   Offset : constant array (Directions) of Offset_Coordinates :=
     [(0, -1), (0, 1), (-1, 0), (1, 0)];

   function "+" (Left : Coordinates;
                 Right : Offset_Coordinates) return Coordinates is
      ((Left.X + Right.X, Left.Y + Right.Y));

   type Shelter_indices is new Positive;
   package Shelter_Lists is new
     Ada.Containers.Vectors (Shelter_indices, Coordinates);
   use Shelter_Lists;

   type Robot_Indices is new Positive;
   --  The initial declaration of Robots allowed for access to more than one
   --  shelter which appeared to be implied in that the possibility of robots
   --  colloding was alluded to. In the example and my input it would appear
   --  that the robots ate isolated from each other and have exactly one
   --  possible shelter.
   type Robots is record
      Start : Coordinates;
      Shelter_Index : Shelter_indices;
      Distance : Distances;
   end record; -- Robots
   package Robot_Lists is new Ada.Containers.Vectors (Robot_Indices, Robots);
   use Robot_Lists;

   type Region_Element is record
      Mine_Map : Mine_Maps.Map := Mine_Maps.Empty_Map;
      Robot_List : Robot_Lists.Vector;
      Shelter_List : Shelter_Lists.Vector;
      Instructions : Distances := 0;
   end record; -- Region_Element

   package Region_Lists is new
     Ada.Containers.Doubly_Linked_Lists (Region_Element);
   use Region_Lists;

   subtype Large_Positive is Long_Long_Integer
     range 1 .. Long_Long_Integer'Last;

   procedure Read_Input  (Region_List : out Region_Lists.List) is

      --  The input consists of the following:
      --  '#' Crystal
      --  '.' Path
      --  '@' The initial position of a robot
      --  'S' The position of a safe shelter
      --  The Mine_Map is populated with the positions of crystal, path and
      --  safe shelter. The initial position of a robot is Path.
      --  The robot list is created with only the Start position known.
      --  The shelter list is populated with shelter positions.
      --  The robots and shelters are individually indexed so thay can be
      --  referred toindividually.
      --  The input consists of several Regions.

      Input_File : File_Type;
      Text : Unbounded_String;
      Region : Region_Element;
      Y : Ordinates := 1;

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_10.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Clear (Region_List);
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         if Length (Text) = 0 then
            --  Blank line, end of region
            if not Is_Empty (Region.Mine_Map) then
               Append (Region_List, Region);
            end if; -- not Is_Empty (Region.Mine_Map)
            Region := (others => <>);
            Y := 1;
         else
            for X in Positive range 1 .. Length (Text) loop
               case Element (Text, X) is
                  when '#' =>
                     Insert (Region.Mine_Map, (X, Y), Crystal);
                  when '.' =>
                     Insert (Region.Mine_Map, (X, Y), Path);
                  when '@' =>
                     Insert (Region.Mine_Map, (X, Y), Path);
                     Append (Region.Robot_List,
                             Robots'(Start => (X, Y), others => <>));
                  when 'S' =>
                     Insert (Region.Mine_Map, (X, Y), Shelter);
                     Append (Region.Shelter_List, Coordinates'(X, Y));
                  when ASCII.CR =>
                     null; -- Tolerate CR LF line endings
                  when others =>
                     raise Data_Error with "Found illegal character '" &
                       Element (Text, X) & "' at (" & X'Img & ',' & Y'Img &
                       ')';
               end case; -- Element (Text, X)
            end loop; -- X in Positive range 1 .. Length (Text)
            Y := @ + 1;
         end if; -- Length (Text) = 0
      end loop; -- not End_Of_File (Input_File)
      if not Is_Empty (Region.Mine_Map) then
         Append (Region_List, Region);
      end if; -- not Is_Empty (Region.Mine_Map)
      Close (Input_File);
   end Read_Input;

   function Part_One (Region_List : in out Region_Lists.List)
                      return Large_Positive is

      function Find_Shelter (P : in Coordinates;
                             Shelter_List : in Shelter_Lists.Vector)
                             return Shelter_indices is

         Result : Shelter_indices := First_Index (Shelter_List);

      begin -- Find_Shelter
         while Result <= Last_Index (Shelter_List) and then
           P /= Shelter_List (Result)
         loop
            Result := @ + 1;
         end loop; -- Result <= Last_Index (Shelter_List) and then
         if Result > Last_Index (Shelter_List) then
            raise Program_Error with "No shelter at :" & P'Img;
         end if; -- Result > Last_Index (Shelter_List)
         return Result;
      end Find_Shelter;

      procedure Find_Path (Mine_Map : in Mine_Maps.Map;
                           Shelter_List : in Shelter_Lists.Vector;
                           Robot : in out Robots) is

         type Q_Elements is record
            Position : Coordinates;
            Distance : Distances := 0;
         end record; -- Q_Elements

         package Q_Int is new
           Ada.Containers.Synchronized_Queue_Interfaces (Q_Elements);

         package Queues is new
           Ada.Containers.Unbounded_Synchronized_Queues (Q_Int);
         use Queues;

         Visited : Coordinste_Sets.Set := Coordinste_Sets.Empty_Set;
         Search_Q : Queues.Queue;
         Current, Next : Q_Elements;
         Np : Coordinates;
         Found : Boolean := False;

      begin -- Find_Path
         Current.Position := Robot.Start;
         Include (Visited, Robot.Start);
         Search_Q.Enqueue (Current);
         while Search_Q.Current_Use > 0 and then not Found loop
            Search_Q.Dequeue (Current);
            Found := Mine_Map (Current.Position) = Shelter;
            if Found then
               Robot.Shelter_Index :=
                 Find_Shelter (Current.Position, Shelter_List);
               Robot.Distance := Current.Distance;
            else
               --  Contiue searching
               for Dn in Directions loop
                  Np := Current.Position + Offset (Dn);
                  if Contains (Mine_Map, Np) and then
                    not Contains (Visited, Np) and then
                    Mine_Map (Np) /= Crystal
                  then
                     Next.Position := Np;
                     Next.Distance := Current.Distance + 1;
                     Include (Visited, Np);
                     Search_Q.Enqueue (Next);
                  end if; -- Contains (Mine_Map, Nr) and then ...
               end loop; -- Dn in Directions
            end if; -- Mine_Map (Cr) = Shelter
         end loop;
      end Find_Path;

      Instruction_Count : Large_Positive := 1;

   begin -- Part_One
      for Region of Region_List loop
         Region.Instructions := 0;
         for Robot of Region.Robot_List loop
            Find_Path (Region.Mine_Map, Region.Shelter_List, Robot);
            Region.Instructions := @ + Robot.Distance;
            --  This assumes no conflict between robots and all the shortest
            --  path can be used;
         end loop; -- Robot of Region.Robot_List
         Instruction_Count := @ * Large_Positive (Region.Instructions);
      end loop; -- Region of Region_List
      return Instruction_Count;
   end Part_One;

   function Part_Two (Region_List : in out Region_Lists.List)
                      return Large_Positive is

      --  Part two strategy for each region do a BFS search. For a next move to
      --  be valid at least one robot must move and the next state must not be
      --  The same as any previous state. The search terminates when all Robots
      --  are in shelters.

      procedure Search (This_Region : in out Region_Element) is

         subtype States is Unbounded_String;

         package State_Sets is new Ada.Containers.Ordered_Sets (States);
         use State_Sets;

         package State_Lists is new
           Ada.Containers.Vectors (Robot_Indices, Coordinates);
         use State_Lists;

         type Q_Elements is record
            State_List : State_Lists.Vector := State_Lists.Empty_Vector;
            Distance : Distances := 0;
         end record; -- Q_Elements

         package Q_Int is new
           Ada.Containers.Synchronized_Queue_Interfaces (Q_Elements);

         package Queues is new
           Ada.Containers.Unbounded_Synchronized_Queues (Q_Int);
         use Queues;

         function Solved (Robot_List : in Robot_Lists.Vector;
                          Shelter_List : in Shelter_Lists.Vector;
                          Current : in Q_Elements) return Boolean is

            Result : Boolean := True;

         begin -- Splved
            for R in Robot_Indices range First_Index (Robot_List) ..
              Last_Index (Robot_List)
            loop
               Result := @ and then Current.State_List (R) =
                 Shelter_List (Robot_List (R).Shelter_Index);
            end loop; -- R in Robot_Indices range First_Index (Robot_List) ...
            return Result;
         end Solved;

         function State (Q_Element : Q_Elements) return States is

            Result : States := Null_Unbounded_String;

         begin -- State
            for R in Robot_Indices range First_Index (Q_Element.State_List) ..
              Last_Index (Q_Element.State_List)
            loop
               Result := @ & Q_Element.State_List (R).X'Img &
                 Q_Element.State_List (R).Y'Img;
            end loop; -- R in Robot_Indices range First_Index (Q_Element ...
            return Result;
         end State;

         function Move (Mine_Map : in Mine_Maps.Map;
                        Current : in Q_Elements;
                        Direction : in Directions) return Q_Elements is

            --  All robots move if possible, only need to check for crystal.

            Next : Q_Elements;

         begin -- Move
            Next.Distance := Current.Distance + 1;
            Next.State_List := Copy (Current.State_List);
            for R in Robot_Indices range First_Index (Current.State_List) ..
              Last_Index (Current.State_List)
            loop
               if Mine_Map (Current.State_List (R) + Offset (Direction)) /=
                 Crystal
               then
                  Next.State_List (R) :=
                    Current.State_List (R) + Offset (Direction);
               end if; -- Mine_Map (Current.State_List (R) + Offset ...
            end loop; -- R in Robot_Indices range First_Index (Current ...
            return Next;
         end Move;

         Search_Q : Queues.Queue;
         Current, Next : Q_Elements;
         State_Set : State_Sets.Set := State_Sets.Empty_Set;
         Finished : Boolean := False;

      begin -- Search
         Current.Distance := 0;
         for R of This_Region.Robot_List loop
            Append (Current.State_List, R.Start);
         end loop; -- R of This_Region.Robot_List
         Search_Q.Enqueue (Current);
         Include (State_Set, State (Current));
         while Current_Use (Search_Q) > 0 and then not Finished loop
            Search_Q.Dequeue (Current);
            Finished := Solved (This_Region.Robot_List,
                                This_Region.Shelter_List, Current);
            if not Finished then
               for D in Directions loop
                  Next := Move (This_Region.Mine_Map, Current, D);
                  if not Contains (State_Set, State (Next)) then
                     -- Put_Line (D'Img & Next'Img);
                     Include (State_Set, State (Next));
                     Search_Q.Enqueue (Next);
                  end if; -- not Contains (State_Set, State (Next))
               end loop; -- D in Directions
            end if; -- not Finished
         end loop; -- Current_Use (Search_Q) > 0 and then
         if Finished then
            This_Region.Instructions := Current.Distance;
         else
            raise Data_Error with "No Solution for this region";
         end if; -- Finished
      end Search;

      Instruction_Count : Large_Positive := 1;

   begin -- Part_Two
      for Region of Region_List loop
         Put_Line ("New region");
         Search (Region);
         Instruction_Count := @ * Large_Positive (Region.Instructions);
      end loop; -- R of Region_List
      return Instruction_Count;
   end Part_Two;

   Region_List : Region_Lists.List;

begin -- December_10
   Read_Input (Region_List);
   Put_Line ("Part One :" & Part_One (Region_List)'Img);
   Put_CPU_Time;
   Put_Line ("Part Two :" & Part_Two (Region_List)'Img);
   Put_CPU_Time;
end December_10;
